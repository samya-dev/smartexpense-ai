import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
};

interface ChatTurn {
  role: 'user' | 'model';
  text: string;
}

const GEMINI_MODELS = [
  'gemini-2.5-flash',
  'gemini-2.0-flash',
  'gemini-2.0-flash-lite',
];

const VALID_CATEGORIES = [
  'food',
  'transport',
  'studies',
  'housing',
  'leisure',
  'health',
  'other',
] as const;

function estimateGoalPriceInCurrency(text: string, currency: string): number {
  const q = text.toLowerCase();
  let mad = 3000;
  if (/(macbook|laptop|pc|computer|ordinateur|حاسوب)/.test(q)) mad = 12000;
  else if (/(iphone|samsung|galaxy|phone|smartphone|t[eé]l[eé]phone|هاتف)/.test(q)) mad = 10000;
  else if (/(ipad|tablet|tablette)/.test(q)) mad = 5500;
  else if (/(ps5|playstation|xbox|nintendo|console)/.test(q)) mad = 5500;
  else if (/(home|house|apartment|appartement|maison|immobilier|منزل|دار)/.test(q)) mad = 200000;
  else if (/(dacia|car|voiture|auto|سيارة)/.test(q)) mad = 120000;
  else if (/(scooter|moto|bike|bicycle|cycle|v[eé]lo|دراجة)/.test(q)) mad = 14000;
  else if (/(trip|travel|vacation|holiday|voyage|flight|سفر|عطلة)/.test(q)) mad = 5000;
  else if (/(emergency|urgence|طوارئ)/.test(q)) mad = 6000;

  if (currency === 'USD') return Math.round(mad / 10);
  if (currency === 'EUR') return Math.round(mad / 10.8);
  return mad;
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

    // Fast semantic category classification mode for AddExpenseScreen
    if (body.classifyOnly === true) {
      const desc = (body.description ?? '').toString().trim();
      if (!desc) {
        return Response.json(
          { category: 'other' },
          { headers: corsHeaders },
        );
      }

      const classifyResult = await callGeminiWithFallback(geminiKey, {
        systemInstruction: {
          parts: [
            {
              text: `You classify personal expense descriptions (in English, French, Arabic, or Moroccan Darija) into exactly ONE category from:
- "food" (meals, coffee, café, restaurant, groceries, snacks, bakery, pâtisserie)
- "transport" (taxi, bus, tram, train, ONCF, fuel, essence, Uber, inDrive, parking, flight)
- "studies" (books, livres, printing, courses, cours, tuition, school, university, scolarité, notebooks)
- "housing" (rent, loyer, electricity, water, Wi-Fi, internet, phone bill, home furniture/repairs)
- "leisure" (cinema, movies, games, gym, sports, outings, travel hotel, subscriptions)
- "health" (medical, médical, doctor, médecin, pharmacy, pharmacie, dentist, hospital, clinique, ordonnance, lab test, glasses)
- "other" (anything else)

Understand semantic meaning across languages (e.g., "consultation médical" -> "health", "facture wifi" -> "housing", "billets train" -> "transport").`,
            },
          ],
        },
        contents: [{ role: 'user', parts: [{ text: desc }] }],
        generationConfig: {
          temperature: 0.1,
          maxOutputTokens: 64,
          responseMimeType: 'application/json',
          responseSchema: {
            type: 'OBJECT',
            properties: {
              category: {
                type: 'STRING',
                enum: [...VALID_CATEGORIES],
              },
            },
            required: ['category'],
          },
        },
      });

      if (!classifyResult.ok) {
        return Response.json(
          { category: 'other' },
          { headers: corsHeaders },
        );
      }

      const raw =
        classifyResult.data?.candidates?.[0]?.content?.parts?.[0]?.text?.trim() ?? '';
      let predicted = 'other';
      try {
        const parsed = JSON.parse(raw);
        const cat = String(parsed.category ?? '').toLowerCase();
        if (VALID_CATEGORIES.includes(cat as any)) {
          predicted = cat;
        }
      } catch {}

      return Response.json(
        { category: predicted },
        { headers: corsHeaders },
      );
    }

    const message: string = (body.message ?? '').toString().trim();
    const locale: string = body.locale ?? 'en';
    const currency: string = ['MAD', 'USD', 'EUR'].includes(body.currency)
      ? body.currency
      : 'MAD';
    const brief: boolean = body.brief ?? false;
    const useBudgets: boolean = body.useBudgets ?? true;
    const useGoals: boolean = body.useGoals ?? true;
    const history: ChatTurn[] = Array.isArray(body.history)
      ? body.history.slice(-14)
      : [];

    if (!message) {
      return Response.json(
        { error: 'Empty message' },
        { status: 400, headers: corsHeaders },
      );
    }

    const now = new Date();
    const monthKey = `${now.getUTCFullYear()}-${String(now.getUTCMonth() + 1).padStart(2, '0')}`;
    const monthStart = `${monthKey}-01T00:00:00Z`;
    const daysInMonth = new Date(
      now.getUTCFullYear(),
      now.getUTCMonth() + 1,
      0,
    ).getUTCDate();
    const daysLeft = Math.max(1, daysInMonth - now.getUTCDate() + 1);

    const [profileRes, expRes, budgetRes, capsRes, goalsRes] = await Promise.all([
      supabase
        .from('profiles')
        .select('display_name, username')
        .eq('id', user.id)
        .maybeSingle(),
      supabase
        .from('expenses')
        .select('id, description, amount_mad, category, expense_date')
        .order('expense_date', { ascending: false })
        .limit(120),
      useBudgets
        ? supabase
            .from('monthly_budgets')
            .select('limit_mad')
            .eq('month_key', monthKey)
            .maybeSingle()
        : Promise.resolve({ data: null, error: null }),
      useBudgets
        ? supabase.from('category_caps').select('category, cap_mad')
        : Promise.resolve({ data: [], error: null }),
      useGoals
        ? supabase
            .from('savings_goals')
            .select('id, title, target_mad, saved_mad, is_completed')
            .eq('is_archived', false)
        : Promise.resolve({ data: [], error: null }),
    ]);

    const queryNames = [
      'profiles',
      'expenses',
      'monthly_budgets',
      'category_caps',
      'savings_goals',
    ];
    for (let i = 0; i < 5; i++) {
      const queryError = [profileRes, expRes, budgetRes, capsRes, goalsRes][i]?.error;
      if (queryError) {
        return Response.json(
          {
            error: `Database query failed for ${queryNames[i]}`,
            detail: String(queryError.message ?? queryError),
          },
          { status: 500, headers: corsHeaders },
        );
      }
    }

    const allExpenses = expRes.data ?? [];
    const monthExpenses = allExpenses.filter(
      (e) => String(e.expense_date ?? '') >= monthStart,
    );
    const spentMad = monthExpenses.reduce(
      (sum, e) => sum + Number(e.amount_mad ?? 0),
      0,
    );
    const limitMad = Number(budgetRes.data?.limit_mad ?? 0);
    const remainingMad = limitMad > 0 ? limitMad - spentMad : 0;
    const safeDailyMad =
      limitMad > 0 && remainingMad > 0 ? remainingMad / daysLeft : 0;

    const byCat: Record<string, number> = {};
    for (const e of monthExpenses) {
      const cat = e.category ?? 'other';
      byCat[cat] = (byCat[cat] ?? 0) + Number(e.amount_mad ?? 0);
    }

    const rate = currency === 'USD' ? 10.0 : currency === 'EUR' ? 10.8 : 1.0;
    const fmt = (mad: number) => `${(mad / rate).toFixed(2)} ${currency}`;

    const userName =
      profileRes.data?.display_name || profileRes.data?.username || 'there';

    const recentLines = allExpenses
      .slice(0, 20)
      .map(
        (e) =>
          `- [id:${e.id}] ${e.description} (${e.category}, ${String(e.expense_date).slice(0, 10)}): ${fmt(Number(e.amount_mad))}`,
      )
      .join('\n');

    const catLines = Object.entries(byCat)
      .map(([c, v]) => `- ${c}: ${fmt(v)}`)
      .join('\n');

    const capsLines = (capsRes.data ?? [])
      .map((c) => `- ${c.category}: cap ${fmt(Number(c.cap_mad))}`)
      .join('\n');

    const capWarnings = (capsRes.data ?? [])
      .map((c) => {
        const capMad = Number(c.cap_mad ?? 0);
        const spentInCategoryMad = byCat[String(c.category)] ?? 0;
        if (capMad <= 0) return '';
        const ratio = spentInCategoryMad / capMad;
        if (ratio >= 1) {
          return `- ${c.category}: reached/exceeded its cap (${fmt(spentInCategoryMad)} spent vs ${fmt(capMad)} cap)`;
        }
        if (ratio >= 0.8) {
          return `- ${c.category}: approaching its cap (${fmt(spentInCategoryMad)} spent vs ${fmt(capMad)} cap)`;
        }
        return '';
      })
      .filter(Boolean)
      .join('\n');

    const goalLines = (goalsRes.data ?? [])
      .map(
        (g) =>
          `- [id:${g.id}] ${g.title}: ${fmt(Number(g.saved_mad))} / ${fmt(Number(g.target_mad))}${g.is_completed ? ' (completed)' : ''}`,
      )
      .join('\n');

    const defaultLang =
      locale === 'fr' ? 'French' : locale === 'ar' ? 'Arabic' : 'English';

    const systemPrompt = `You are Nour, an intelligent, warm, ChatGPT-style AI assistant and personal financial advisor inside Miza AI.
You are talking with ${userName}.
Language rule: Respond naturally in the exact language the user writes in (English, French, Arabic, or Moroccan Darija). Default to ${defaultLang} if ambiguous.

CONVERSATIONAL INTELLIGENCE (BEHAVE LIKE CHATGPT):
- Answer ANY question the user asks thoughtfully, warmly, and directly — whether it is a greeting ("hello", "salam"), a big life/purchase plan ("what can I do to buy a Dacia?"), budgeting strategy, math, or general advice.
- When giving financial or goal-planning advice (such as buying a car like a Dacia, saving for a trip, or cutting spending), use concrete numbers from the USER'S LIVE WALLET SNAPSHOT below (remaining budget, safe daily spend, current spending) to build a realistic, actionable step-by-step plan, and offer to create the savings goal if they want.
- Format replies cleanly with Markdown (**bold** key figures, short bullet lists) so they are effortless to read.
- NEVER refuse a conversational question or ask the user to rephrase with an item name and amount unless they explicitly asked you to record/delete/update a wallet entry without giving the needed details.

WALLET ACTION EXECUTION (JSON FIELD "action"):
- Only trigger a wallet mutation when the user clearly asks to create/add, delete/remove, or edit/set an expense, goal, budget, or category cap.
- For all questions, greetings, advice, forecasts, and brainstorming ("hello", "what can I do to buy a Dacia?", "forecast month end", "top spending leaks"), ALWAYS set action.type to "none" and put your full helpful answer in "reply".
- ZERO-BUDGET GUARD: If Monthly budget limit is "Not set" (0), set action.type to "none" whenever the user asks to log/add an expense, and politely explain that a monthly budget must be set first (e.g. "Set my monthly budget to 3000 MAD").
- Multilingual intent examples:
  * "hello" / "salam" -> action.type = "none", friendly greeting mentioning how you can help with their wallet or goals
  * "what can I do to buy a Dacia?" -> action.type = "none", detailed savings plan based on their live budget & remaining balance
  * "35 dh café" -> create_expense (description: "Café", amount: 35, category: "food")
  * "khllast 120 mad f transport" -> create_expense (description: "Transport", amount: 120, category: "transport")
  * "khllast 50 dh f restaurant" -> create_expense (description: "Restaurant", amount: 50, category: "food")
  * "sjel 25 dh taxi" -> create_expense (description: "Taxi", amount: 25, category: "transport")
  * "consultation médical 200 mad" -> create_expense (description: "Consultation médical", amount: 200, category: "health")
  * "Goal: cycle 30000, I'm starting by 4000" -> create_goal (title: "Cycle", targetAmount: 30000, savedAmount: 4000)
  * "set food cap to 800" -> set_category_cap (category: "food", amount: 800)
  * "supprime le dernier café" -> delete_expense
  * "أنشئ هدف سفر 5000" -> create_goal (title: "سفر", targetAmount: 5000)

ACTION SCHEMAS:
1. "create_expense" (ONLY when Monthly budget limit > 0):
  - Classify "category" across EN/FR/AR/Darija: "food", "transport", "studies", "housing", "leisure", "health", or "other".
  - Set: description, amount (> 0), currency ("MAD" | "USD" | "EUR", default "${currency}"), category.
2. "delete_expense":
  - Match target transaction from RECENT TRANSACTIONS: set "expenseId", "description", and "amount".
3. "create_goal":
  - Clean short capitalized "title", "targetAmount" (> 0; estimate realistic market price in ${currency} if omitted), "savedAmount" (>= 0), "currency", "icon" ("home" | "laptop" | "car" | "flight" | "school" | "savings").
4. "add_to_goal":
  - Set: goalId, title, amount (> 0), currency.
5. "set_budget":
  - Set: amount (> 0), currency ("MAD" | "USD" | "EUR").
6. "set_category_cap":
  - Set: category, amount (> 0), currency ("MAD" | "USD" | "EUR").
7. "none":
  - All greetings, advice, explanations, forecasts, and general conversation.

LENGTH PREFERENCE:
- ${brief ? 'Keep replies concise (2–4 crisp sentences).' : 'Give clear, well-structured explanations with helpful next steps.'}

USER'S LIVE WALLET SNAPSHOT (${monthKey}):
- Active currency: ${currency}
- Spent this month: ${fmt(spentMad)} (${monthExpenses.length} transactions)
- Monthly budget limit: ${limitMad > 0 ? fmt(limitMad) : 'Not set'}
- Remaining budget this month: ${limitMad > 0 ? fmt(remainingMad) : 'N/A'}
- Days left in month: ${daysLeft}
- Safe daily spend: ${limitMad > 0 ? fmt(safeDailyMad) : 'N/A'}

THIS MONTH BY CATEGORY:
${catLines || '- No expenses logged this month'}

CATEGORY CAPS:
${capsLines || '- None set'}

CATEGORY-CAP WARNINGS:
${capWarnings || '- No category cap warning'}

ACTIVE SAVINGS GOALS:
${goalLines || '- None set'}

RECENT TRANSACTIONS (newest first):
${recentLines || '- None yet'}`;

    const contents = [
      ...history
        .filter((h) => h && typeof h.text === 'string' && h.text.trim().length > 0)
        .map((h) => ({
          role: h.role === 'model' ? 'model' : 'user',
          parts: [{ text: h.text.trim() }],
        })),
      { role: 'user', parts: [{ text: message }] },
    ];

    const geminiResult = await callGeminiWithFallback(geminiKey, {
      systemInstruction: { parts: [{ text: systemPrompt }] },
      contents,
      generationConfig: {
        temperature: 0.5,
        maxOutputTokens: 2048,
        responseMimeType: 'application/json',
        responseSchema: {
          type: 'OBJECT',
          properties: {
            reply: { type: 'STRING' },
            action: {
              type: 'OBJECT',
              properties: {
                type: {
                  type: 'STRING',
                  enum: [
                    'none',
                    'create_expense',
                    'delete_expense',
                    'create_goal',
                    'add_to_goal',
                    'set_budget',
                    'set_category_cap',
                  ],
                },
                expenseId: { type: 'STRING' },
                goalId: { type: 'STRING' },
                description: { type: 'STRING' },
                title: { type: 'STRING' },
                amount: { type: 'NUMBER' },
                targetAmount: { type: 'NUMBER' },
                savedAmount: { type: 'NUMBER' },
                currency: { type: 'STRING', enum: ['MAD', 'USD', 'EUR'] },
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
                icon: {
                  type: 'STRING',
                  enum: ['savings', 'home', 'laptop', 'car', 'flight', 'school'],
                },
              },
              required: ['type'],
            },
          },
          required: ['reply', 'action'],
        },
      },
    });

    if (!geminiResult.ok) {
      return Response.json(
        {
          error: 'Gemini request failed',
          status: geminiResult.status,
          detail: geminiResult.detail,
        },
        { status: 502, headers: corsHeaders },
      );
    }

    const rawText =
      geminiResult.data?.candidates?.[0]?.content?.parts?.[0]?.text?.trim() ?? '';

    let reply = 'Sorry, I could not generate a reply right now.';
    let action: Record<string, unknown> = { type: 'none' };

    try {
      const parsed = JSON.parse(rawText);
      if (typeof parsed.reply === 'string' && parsed.reply.trim()) {
        reply = parsed.reply.trim();
      }
      if (parsed.action && typeof parsed.action === 'object') {
        action = parsed.action;
      }
    } catch {
      if (rawText) reply = rawText;
    }

    const actionType = typeof action?.type === 'string' ? action.type : 'none';

    if (actionType === 'create_expense') {
      if (limitMad <= 0) {
        action = { type: 'none' };
        reply =
          locale === 'fr'
            ? 'Définissez d’abord votre budget mensuel avant d’enregistrer une dépense (par exemple « Fixe mon budget mensuel à 3000 MAD »).'
            : locale === 'ar'
              ? 'حدّد ميزانيتك الشهرية أولًا قبل تسجيل المصروف (مثال: «ضع ميزانيتي الشهرية على 3000 درهم»).'
              : 'Please set a monthly budget first before logging an expense (for example, "Set my monthly budget to 3000 MAD").';
      } else {
        const rawCat = String(action.category ?? '').toLowerCase();
        if (!VALID_CATEGORIES.includes(rawCat as any)) {
          action.category = 'other';
        }
      }
    }

    if (actionType === 'create_goal') {
      const actCurrency = ['MAD', 'USD', 'EUR'].includes(String(action.currency))
        ? String(action.currency)
        : currency;
      const tAmt = Number(action.targetAmount ?? 0);
      const amt = Number(action.amount ?? 0);
      const goalTitle = String(action.title ?? action.description ?? '')
        .replace(/^[\s.:,\-]+|[\s.:,\-]+$/g, '')
        .trim();
      if (goalTitle) action.title = goalTitle;

      if (tAmt > 0) {
        action.targetAmount = tAmt;
      } else if (amt > 0) {
        action.targetAmount = amt;
      } else {
        action.targetAmount = estimateGoalPriceInCurrency(
          `${goalTitle} ${message}`,
          actCurrency,
        );
      }
    }

    // Only guard against explicit first-person claims of completed wallet edits
    const claimsExecution =
      /\b(i['’]?ve\s+(created|added|logged|deleted|removed|updated|set)|i\s+(have\s+)?(created|added|logged|deleted|removed|updated|set)\s+(your|the|a|an|that|this)|j['’]ai\s+(créé|ajouté|supprimé|modifié|fixé)|تم\s+(إنشاء|إضافة|حذف|تعديل))\b/i.test(
        reply,
      );

    if (actionType === 'none' && claimsExecution && limitMad > 0) {
      reply =
        locale === 'fr'
          ? "Je n'ai pas encore enregistré cette action. Précisez le nom et le montant (ex. « Crée un objectif MacBook 12000 MAD » ou « Ajoute 45 MAD café ») pour que je l'exécute."
          : locale === 'ar'
            ? 'لم يتم حفظ هذه العملية بعد. اكتب الاسم والمبلغ بوضوح (مثال: «أنشئ هدف حاسوب 12000 درهم» أو «أضف 45 درهم قهوة») لتنفيذها.'
            : 'I haven’t saved that change yet. Repeat with the item name and amount (e.g. "Create a MacBook goal for 12000 MAD" or "Add 45 MAD coffee") so I can execute it.';
    }

    return Response.json(
      {
        reply,
        action,
        model: geminiResult.model,
        safeDailyMad,
        spentMad,
        remainingMad,
        daysLeft,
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
