// Luminote AI Proxy — Cloudflare Worker
// Keeps your Gemini API key server-side; all users hit this URL.
//
// DEPLOY STEPS:
//   1. Install Wrangler:  npm install -g wrangler
//   2. Login:             wrangler login
//   3. Deploy worker:     wrangler deploy  (from this folder)
//   4. Add your key:      wrangler secret put GEMINI_API_KEY
//                         (paste the key from aistudio.google.com when prompted)
//   5. Copy the published URL (e.g. https://luminote-ai.YOUR_NAME.workers.dev)
//      and paste it into lib/services/ai_config.dart

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
};

const GEMINI_URL =
  'https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent';

export default {
  async fetch(request, env) {
    // Pre-flight
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS });
    }

    if (request.method !== 'POST') {
      return json({ error: 'Only POST is supported.' }, 405);
    }

    let prompt;
    try {
      const body = await request.json();
      prompt = body.prompt;
    } catch {
      return json({ error: 'Invalid JSON body.' }, 400);
    }

    if (!prompt || typeof prompt !== 'string' || prompt.trim().length === 0) {
      return json({ error: 'Missing or empty prompt.' }, 400);
    }

    if (!env.GEMINI_API_KEY) {
      return json({ error: 'Server not configured. Contact the app developer.' }, 503);
    }

    let geminiRes;
    try {
      geminiRes = await fetch(`${GEMINI_URL}?key=${env.GEMINI_API_KEY}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contents: [{ parts: [{ text: prompt.trim() }] }],
          generationConfig: { temperature: 0.7, maxOutputTokens: 1024 },
        }),
      });
    } catch (e) {
      return json({ error: 'Could not reach AI service. Try again.' }, 502);
    }

    if (!geminiRes.ok) {
      return json({ error: `AI returned status ${geminiRes.status}. Try again.` }, 502);
    }

    const data = await geminiRes.json();
    const text = data?.candidates?.[0]?.content?.parts?.[0]?.text ?? '';

    if (!text) {
      return json({ error: 'Empty response from AI. Try again.' }, 502);
    }

    return json({ text });
  },
};

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, 'Content-Type': 'application/json' },
  });
}
