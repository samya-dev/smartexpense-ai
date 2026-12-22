import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

const GEMINI_MODELS = [
  'gemini-2.0-flash',
  'gemini-2.5-flash',
  'gemini-2.0-flash-lite',
];

const ALLOWED_CATEGORIES = [
  'food',
  'transport',
  'studies',
  'housing',
  'leisure',
  'health',
  'other',
];

interface RawSplit {
  category?: unknown;
  amount?: unknown;
  label?: unknown;
}

async function callGeminiWithFallback(
  geminiKey: string,
  payload: Record<string, unknown>,
): Promise<{ ok: true; data: any; model: string } | { ok: false; status: number; detail: string }> {
  let lastStatus = 502;
  let lastDetail = 'No model succeeded';

  for (const model of GEMINI_MODELS) {
    let resp: Response;
    try {
      resp = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${geminiKey}`,
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify(payload),
          signal: AbortSignal.timeout(15000),
        },
      );
    } catch (err) {
      lastStatus = 504;
      lastDetail = String(err);
      continue;
    }

    if (resp.ok) {
      const data = await resp.json();
      return { ok: true, data, model };
    }

    lastStatus = resp.status;
    lastDetail = await resp.text();
    if (resp.status !== 404 && resp.status !== 400 && resp.status !== 503) {
      break;
    }
  }

  return { ok: false, status: lastStatus, detail: lastDetail };
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get('Authorization');
    if (!authHeader) {
      return Response.json(
        { error: 'Missing Authorization header' },
        { status: 401, headers: corsHeaders },
      );
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY')!;
    const geminiKey = Deno.env.get('GEMINI_API_KEY');
    if (!geminiKey) {
      return Response.json(
        { error: 'GEMINI_API_KEY is not set in Supabase Secrets' },
        { status: 500, headers: corsHeaders },
      );
    }

    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const {
      data: { user },
      error: userErr,
    } = await supabase.auth.getUser();
    if (userErr || !user) {
      return Response.json(
        { error: 'Unauthorized' },
        { status: 401, headers: corsHeaders },
      );
    }

    const body = await req.json();
    const ocrText: string = (body.ocrText ?? '').toString().trim();
    const defaultCurrency: string = ['MAD', 'USD', 'EUR'].includes(body.defaultCurrency)
      ? body.defaultCurrency
      : 'MAD';

    if (!ocrText) {
      return Response.json(
        { error: 'Empty ocrText' },
        { status: 400, headers: corsHeaders },
      );
    }

    const todayIso = new Date().toISOString().slice(0, 10);

    const prompt = `Extract structured receipt fields from this raw OCR text.
Rules:
- "merchant": clean store/restaurant/vendor name (capitalized, concise).
- "amount": final total paid as a positive number (look for TOTAL, NET A PAYER, MONTANT TTC, TOTAL DUE; ignore subtotal or change).
- "currency": detect "MAD" (DH, DHS, MAD), "USD" ($, USD), or "EUR" (€, EUR). Default to "${defaultCurrency}" if unclear.
- "date": receipt date formatted strictly as YYYY-MM-DD (default "${todayIso}" if missing/unreadable).
- "category": dominant category among "food", "transport", "studies", "housing", "leisure", "health", "other".
- "splits": group the purchased line items by category when distinct categories exist on the same receipt (for example, a hypermarket receipt like Marjane or Carrefour containing both groceries/food and electronics/household/school supplies).
  - Each split item has:
    - "category": one of the allowed categories.
    - "amount": subtotal for that category (positive number). The sum of all split amounts MUST equal the final "amount" paid (distribute any global discount or rounding proportionally or into the largest group).
    - "label": very short 1-3 word description of the items in that group (e.g., "Groceries", "Electronics", "School supplies").
  - If all items belong to a single category, return one split matching the total.
- Classify by semantic meaning across English, French, Arabic, and Moroccan Darija; do not rely only on exact words.
- Health examples: medical, médical, pharmacie, médecin, doctor, hospital, clinique, ordonnance, طبيب, صيدلية.
- Housing examples: loyer, électricité, eau, internet, كراء, électroménager, household, home goods.
- Studies examples: livres, cours, université, scolarité, fournitures scolaires, cahier, stylo.

OCR TEXT:
${ocrText}`;

    const geminiResult = await callGeminiWithFallback(geminiKey, {
      contents: [{ role: 'user', parts: [{ text: prompt }] }],
      generationConfig: {
        temperature: 0.1,
        maxOutputTokens: 768,
        responseMimeType: 'application/json',
        responseSchema: {
          type: 'OBJECT',
          properties: {
            merchant: { type: 'STRING' },
            amount: { type: 'NUMBER' },
            currency: { type: 'STRING', enum: ['MAD', 'USD', 'EUR'] },
            date: { type: 'STRING' },
            category: {
              type: 'STRING',
              enum: ALLOWED_CATEGORIES,
            },
            splits: {
              type: 'ARRAY',
              items: {
                type: 'OBJECT',
                properties: {
                  category: { type: 'STRING', enum: ALLOWED_CATEGORIES },
                  amount: { type: 'NUMBER' },
                  label: { type: 'STRING' },
                },
                required: ['category', 'amount', 'label'],
              },
            },
          },
          required: ['merchant', 'amount', 'currency', 'date', 'category', 'splits'],
        },
      },
    });

    if (!geminiResult.ok) {
      return Response.json(
        { error: 'Gemini receipt extraction failed', detail: geminiResult.detail },
        { status: 502, headers: corsHeaders },
      );
    }

    const rawText =
      geminiResult.data?.candidates?.[0]?.content?.parts?.[0]?.text?.trim() ?? '{}';
    const parsed = JSON.parse(rawText);
    const num = Number(parsed.amount);
    let safeAmount = Number.isFinite(num) && num >= 0 ? Math.round(num * 100) / 100 : 0;

    // Merge and sanitize category splits
    const mergedMap = new Map<string, { category: string; amount: number; labels: string[] }>();
    const rawSplits: RawSplit[] = Array.isArray(parsed.splits) ? parsed.splits : [];

    for (const item of rawSplits) {
      const cat = ALLOWED_CATEGORIES.includes(String(item?.category))
        ? String(item.category)
        : 'other';
      const amt = Number(item?.amount);
      if (!Number.isFinite(amt) || amt <= 0) continue;
      const lbl = String(item?.label ?? '').trim();

      const existing = mergedMap.get(cat);
      if (existing) {
        existing.amount = Math.round((existing.amount + amt) * 100) / 100;
        if (lbl && !existing.labels.includes(lbl)) {
          existing.labels.push(lbl);
        }
      } else {
        mergedMap.set(cat, {
          category: cat,
          amount: Math.round(amt * 100) / 100,
          labels: lbl ? [lbl] : [],
        });
      }
    }

    const splits = Array.from(mergedMap.values()).map((entry) => ({
      category: entry.category,
      amount: entry.amount,
      label: entry.labels.slice(0, 2).join(', '),
    }));

    // Reconcile split sum with total paid so budget math never drifts
    if (splits.length > 0) {
      const splitSum = Math.round(splits.reduce((acc, s) => acc + s.amount, 0) * 100) / 100;
      if (safeAmount <= 0) {
        safeAmount = splitSum;
      } else if (Math.abs(safeAmount - splitSum) > 0.009) {
        let largestIdx = 0;
        for (let i = 1; i < splits.length; i++) {
          if (splits[i].amount > splits[largestIdx].amount) largestIdx = i;
        }
        const adjusted = Math.round((splits[largestIdx].amount + (safeAmount - splitSum)) * 100) / 100;
        if (adjusted > 0) {
          splits[largestIdx].amount = adjusted;
        }
      }
    }

    let category = ALLOWED_CATEGORIES.includes(String(parsed.category))
      ? String(parsed.category)
      : 'other';
    if (splits.length > 0 && category === 'other') {
      const dominant = splits.reduce((best, cur) => (cur.amount > best.amount ? cur : best));
      category = dominant.category;
    }

    return Response.json(
      {
        merchant: String(parsed.merchant ?? '').trim(),
        amount: safeAmount,
        currency: ['MAD', 'USD', 'EUR'].includes(parsed.currency)
          ? parsed.currency
          : defaultCurrency,
        date: String(parsed.date ?? todayIso).trim(),
        category,
        splits,
      },
      { headers: corsHeaders },
    );
  } catch (err) {
    return Response.json(
      { error: String(err) },
      { status: 500, headers: corsHeaders },
    );
  }
});
