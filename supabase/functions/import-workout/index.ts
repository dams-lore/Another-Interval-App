// Edge Function « import-workout » : photo d'une séance -> séance structurée (JSON).
// La clé de l'IA (secret ANTHROPIC_API_KEY) reste ici, jamais dans l'app.
// Contrôles : utilisateur connecté (même anonyme), consentement IA, interrupteur, quota gratuit.
// Aucune image n'est conservée : elle n'existe que le temps de l'appel.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const MODEL = "claude-sonnet-5-5";
const MAX_IMAGE_BASE64_CHARS = 7_000_000; // ~5 Mo d'image
const FORMATS = ["for_time", "amrap", "intervals", "emom"];
const STEP_TYPES = ["reps", "distance", "time"];

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function prompt(today: string): string {
  return `Analyse cette image d'un workout fitness et extrais les informations. Réponds UNIQUEMENT avec un objet JSON valide, sans texte ni backticks, avec cette structure exacte:
{
  "name": "nom du workout (si visible dans l'image, sinon 'WOD ${today}')",
  "format": "for_time" | "amrap" | "intervals" | "emom",
  "cap_time": <secondes totales si AMRAP ou time cap, sinon null>,
  "rounds": <nombre de rounds / sets / intervalles si intervals ou emom, sinon null>,
  "interval_seconds": <durée en secondes de chaque intervalle si emom, sinon null>,
  "steps": [
    {
      "type": "reps" | "distance" | "time",
      "movement": "nom du mouvement",
      "value": <nombre>,
      "unit": "km" | "m" | "mi" | "s" | "min" | "cal" | null,
      "weight": <kg si précisé, sinon null>,
      "notes": "infos supplémentaires si utile, sinon null"
    }
  ]
}
Règles:
- format "for_time" si c'est une séquence à finir le plus vite possible
- format "amrap" si il y a un time cap et l'objectif est max rounds
- format "emom" pour « Every X:XX x N », « EMOM », « E2MOM », « every X minutes » : rounds = N, interval_seconds = durée de X en secondes (ex: « Every 5:00 x 6 sets » => rounds 6, interval_seconds 300). Les steps sont TOUT ce qu'il faut faire pendant UN intervalle, dans l'ordre
- format "intervals" si il y a des répétitions de work/rest/rounds
- Pour les reps: type="reps", pas d'unit
- Pour les calories (rameur, ski, bike): type="reps", unit="cal"
- Pour les distances: type="distance", unit="km" ou "m" ou "mi"
- Pour les temps: type="time", unit="s" ou "min"
- Si deux valeurs hommes/femmes sont données (ex: 20/16), prends la première pour value et indique « H/F : 20/16 » dans notes
- Si plusieurs niveaux sont proposés (RX, Scaled...), prends uniquement le niveau RX (ou le premier)
- Ignore les emojis, les titres décoratifs et le texte de présentation
- Si un cap time est indiqué (ex: "12 min AMRAP"), cap_time = 720
- Ne mets jamais de commentaires dans le JSON`;
}

// deno-lint-ignore no-explicit-any
function validate(dto: any): string | null {
  if (!dto || typeof dto !== "object") return "réponse vide";
  if (!FORMATS.includes(dto.format)) return "format inconnu";
  if (!Array.isArray(dto.steps) || dto.steps.length === 0) return "aucune étape";
  for (const step of dto.steps) {
    if (!STEP_TYPES.includes(step?.type)) return "type d'étape inconnu";
    if (typeof step.movement !== "string" || step.movement.trim() === "") return "mouvement manquant";
    if (typeof step.value !== "number" || !(step.value > 0)) return "valeur invalide";
  }
  return null;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL")!;
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const anthropicKey = Deno.env.get("ANTHROPIC_API_KEY");
  const authorization = req.headers.get("Authorization") ?? "";

  // 1. Qui appelle ? (le jeton de l'app, y compris une session anonyme)
  const userClient = createClient(url, anonKey, { global: { headers: { Authorization: authorization } } });
  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData.user) return json({ error: "not_authenticated" }, 401);
  const userId = userData.user.id;

  const admin = createClient(url, serviceKey);

  // 2. Interrupteur et quota (réglés dans la table remote_config)
  const { data: config } = await admin.from("remote_config").select("key, value").in("key", ["ai_import_enabled", "ai_import_free_quota"]);
  const settings = Object.fromEntries((config ?? []).map((row) => [row.key, row.value]));
  if (settings["ai_import_enabled"] === false) return json({ error: "import_disabled" }, 503);
  const freeQuota = typeof settings["ai_import_free_quota"] === "number" ? settings["ai_import_free_quota"] : 3;

  // 3. Consentement à l'envoi de la photo à l'IA (dernier choix enregistré)
  const { data: consent } = await admin
    .from("consents").select("accepted").eq("user_id", userId).eq("type", "ai_photo_import")
    .order("created_at", { ascending: false }).limit(1).maybeSingle();
  if (!consent?.accepted) return json({ error: "consent_required" }, 403);

  const { count: usedCount } = await admin
    .from("ai_imports").select("id", { count: "exact", head: true }).eq("user_id", userId).eq("status", "succeeded");
  if ((usedCount ?? 0) >= freeQuota) return json({ error: "quota_exceeded", used: usedCount, quota: freeQuota }, 429);

  // 4. Lecture et contrôle de la requête
  // deno-lint-ignore no-explicit-any
  let body: any;
  try { body = await req.json(); } catch { return json({ error: "invalid_body" }, 400); }
  const image = body?.image_base64;
  const mimeType = body?.mime_type ?? "image/jpeg";
  const today = typeof body?.today === "string" ? body.today.slice(0, 20) : "";
  if (typeof image !== "string" || image.length === 0) return json({ error: "image_missing" }, 400);
  if (image.length > MAX_IMAGE_BASE64_CHARS) return json({ error: "image_too_large" }, 413);
  if (!["image/jpeg", "image/png", "image/webp"].includes(mimeType)) return json({ error: "unsupported_image_type" }, 415);
  if (!anthropicKey) return json({ error: "server_not_configured" }, 500);

  const { data: importRow } = await admin.from("ai_imports").insert({ user_id: userId, status: "started", model: MODEL }).select("id").single();
  const importId = importRow?.id;
  const fail = async (code: string, status: number, detail?: string) => {
    if (importId) await admin.from("ai_imports").update({ status: "failed", error: detail ?? code }).eq("id", importId);
    return json({ error: code }, status);
  };

  // 5. Appel à l'IA (la clé reste côté serveur)
  let reply: Response;
  try {
    reply = await fetch("https://api.anthropic.com/v1/messages", {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-api-key": anthropicKey, "anthropic-version": "2023-06-01" },
      body: JSON.stringify({
        model: MODEL,
        max_tokens: 2000,
        messages: [{
          role: "user",
          content: [
            { type: "image", source: { type: "base64", media_type: mimeType, data: image } },
            { type: "text", text: prompt(today) },
          ],
        }],
      }),
    });
  } catch (error) {
    return await fail("ai_unreachable", 502, String(error));
  }
  if (!reply.ok) return await fail("ai_error", 502, `HTTP ${reply.status}`);

  const payload = await reply.json();
  const text: string = payload?.content?.find((block: { type: string }) => block.type === "text")?.text ?? "";
  // deno-lint-ignore no-explicit-any
  let dto: any;
  try {
    dto = JSON.parse(text.replace(/```json|```/g, "").trim());
  } catch {
    return await fail("invalid_ai_output", 422);
  }
  const problem = validate(dto);
  if (problem) return await fail("invalid_ai_output", 422, problem);

  if (importId) {
    await admin.from("ai_imports").update({
      status: "succeeded",
      input_tokens: payload?.usage?.input_tokens ?? null,
      output_tokens: payload?.usage?.output_tokens ?? null,
    }).eq("id", importId);
  }
  return json({ workout: dto, remaining: Math.max(0, freeQuota - ((usedCount ?? 0) + 1)) });
});
