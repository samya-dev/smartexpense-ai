import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

const GEMINI_MODELS = [
  'gemini-3.8-flash',
  'gemini-3.5-flash-lite',
  'gemini-4-hydrogen',
];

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
- "category": one of "food", "transport", "studies", "housing", "leisure", "health", "other".
- Classify by semantic meaning across English, French, Arabic, and Moroccan Darija; do not rely only on exact words.
- Health examples: medical, médical, pharmacie, médecin, doctor, hospital, clinique, ordonnance, طبيب, صيدلية.
- Housing examples: loyer, électricité, eau, internet, كراء.
- Studies examples: livres, cours, université, scolarité.

OCR TEXT:
${ocrText}`;

    const geminiResult = await callGeminiWithFallback(geminiKey, {
      contents: [{ role: 'user', parts: [{ text: prompt }] }],
      generationConfig: {
        temperature: 0.1,
        maxOutputTokens: 512,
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
              enum: [
                'food',
                'transport',
                'studies',
                'housing',
                'leisure',
                'health',
                'other',
              ],
            },
          },
          required: ['merchant', 'amount', 'currency', 'date', 'category'],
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
    const safeAmount = Number.isFinite(num) && num >= 0 ? num : 0;
    const allowedCategories = [
      'food',
      'transport',
      'studies',
      'housing',
      'leisure',
      'health',
      'other',
    ];
    const category = allowedCategories.includes(String(parsed.category))
      ? String(parsed.category)
      : 'other';

    return Response.json(
      {
        merchant: String(parsed.merchant ?? '').trim(),
        amount: safeAmount,
        currency: ['MAD', 'USD', 'EUR'].includes(parsed.currency)
          ? parsed.currency
          : defaultCurrency,
        date: String(parsed.date ?? todayIso).trim(),
        category,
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