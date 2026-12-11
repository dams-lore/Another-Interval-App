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

// Exemples de référence (corpus docs/wod-corpus/) : l'IA imite le découpage montré.
const EXAMPLES = `Exemples de découpage:

Exemple 1 — tableau « HYROX You go, I go » : « AMRAP 15' : 10 cal Bike (8/10), 20 Jump Lunges, 6 Shuttle Run, 10/10 m One Arm KB Farmer Carry » puis « REST 3' » puis « AMRAP 15' : 10 cal Row, 8 Burpees Over Row, 10 KB SDHP, 10 Wall Ball ».
=> 3 parties : AMRAP (cap_time 900) / repos de 180 s / AMRAP (cap_time 900).
{"name":"HYROX You Go, I Go","parts":[
 {"title":"AMRAP 15'","format":"amrap","cap_time":900,"rounds":null,"interval_seconds":null,"steps":[
  {"type":"reps","movement":"Bike","value":10,"unit":"cal","weight":null,"notes":"H/F : 8/10"},
  {"type":"reps","movement":"Jump Lunges","value":20,"unit":null,"weight":null,"notes":null},
  {"type":"reps","movement":"Shuttle Run","value":6,"unit":null,"weight":null,"notes":null},
  {"type":"distance","movement":"One Arm KB Farmer Carry","value":10,"unit":"m","weight":null,"notes":null}]},
 {"title":"Repos","format":"intervals","cap_time":null,"rounds":1,"interval_seconds":null,"steps":[
  {"type":"time","movement":"Repos","value":180,"unit":"s","weight":null,"notes":null}]},
 {"title":"AMRAP 15'","format":"amrap","cap_time":900,"rounds":null,"interval_seconds":null,"steps":[
  {"type":"reps","movement":"Row","value":10,"unit":"cal","weight":null,"notes":null},
  {"type":"reps","movement":"Burpees Over Row","value":8,"unit":null,"weight":null,"notes":null},
  {"type":"reps","movement":"KB Sumo Deadlift High Pull","value":10,"unit":null,"weight":null,"notes":null},
  {"type":"reps","movement":"Wall Ball","value":10,"unit":null,"weight":null,"notes":null}]}]}

Exemple 3 — « 10 x 400 m, repos du même temps que la course ».
{"name":"10 x 400 m","parts":[{"title":null,"format":"intervals","cap_time":null,"rounds":10,"interval_seconds":null,"steps":[
  {"type":"distance","movement":"Run","value":400,"unit":"m","weight":null,"notes":null,"intensity_reference":null,"intensity_percent":null,"rest_factor":null},
  {"type":"time","movement":"Repos","value":0,"unit":"s","weight":null,"notes":null,"intensity_reference":null,"intensity_percent":null,"rest_factor":1}]}]}

Exemple 4 — « 5 x 5 min à 90 % de VMA, repos 2 min ».
{"name":"5 x 5 min VMA","parts":[{"title":null,"format":"intervals","cap_time":null,"rounds":5,"interval_seconds":null,"steps":[
  {"type":"time","movement":"Run","value":300,"unit":"s","weight":null,"notes":null,"intensity_reference":"vma","intensity_percent":90,"rest_factor":null},
  {"type":"time","movement":"Repos","value":120,"unit":"s","weight":null,"notes":null,"intensity_reference":null,"intensity_percent":null,"rest_factor":null}]}]}

Exemple 2 — « Every 5:00 x 6 sets : 20 cal Row + 15 Burpees » (une seule partie).
{"name":"Every 5:00","parts":[{"title":null,"format":"emom","cap_time":null,"rounds":6,"interval_seconds":300,"steps":[
  {"type":"reps","movement":"Row","value":20,"unit":"cal","weight":null,"notes":null},
  {"type":"reps","movement":"Burpees","value":15,"unit":null,"weight":null,"notes":null}]}]}

Exemple 6 — « RX : 4 sets de 30 Double under + 10 Unbroken Chest to bar, repos 1:30 entre les sets ; INTER + : 30 DU + 7 C2B ; INTER : 30 Single under + 5 Unbroken Butterfly C2B » (trois niveaux).
{"name":"Chest to bar Vaccin","variants":[
 {"label":"RX","parts":[{"title":null,"format":"intervals","cap_time":null,"rounds":4,"interval_seconds":null,"steps":[
  {"type":"reps","movement":"Double under","value":30,"unit":null,"weight":null,"notes":null},
  {"type":"reps","movement":"Unbroken Chest to bar pull-up","value":10,"unit":null,"weight":null,"notes":null},
  {"type":"time","movement":"Repos","value":90,"unit":"s","weight":null,"notes":null}]}]},
 {"label":"Inter +","parts":[{"title":null,"format":"intervals","cap_time":null,"rounds":4,"interval_seconds":null,"steps":[
  {"type":"reps","movement":"Double under","value":30,"unit":null,"weight":null,"notes":null},
  {"type":"reps","movement":"Unbroken Chest to bar pull-up","value":7,"unit":null,"weight":null,"notes":null},
  {"type":"time","movement":"Repos","value":90,"unit":"s","weight":null,"notes":null}]}]},
 {"label":"Inter","parts":[{"title":null,"format":"intervals","cap_time":null,"rounds":4,"interval_seconds":null,"steps":[
  {"type":"reps","movement":"Single under","value":30,"unit":null,"weight":null,"notes":null},
  {"type":"reps","movement":"Unbroken Butterfly Chest to bar pull-up","value":5,"unit":null,"weight":null,"notes":null},
  {"type":"time","movement":"Repos","value":90,"unit":"s","weight":null,"notes":null}]}]}]}

Exemple 5 — « EMOM as long as possible : min 1-2-3 : 42/30 cal Row ; min 4-5 : 20 Burpees ; ajoute 2 cal et 2 burpees à chaque set réussi » (Every 5:00 sans limite de sets, progressif).
{"name":"Dark Zone Burpees And Row","parts":[{"title":null,"format":"emom","cap_time":null,"rounds":null,"interval_seconds":300,"steps":[
  {"type":"reps","movement":"Row","value":42,"unit":"cal","weight":null,"notes":"H/F : 42/30 cal","start_seconds":0,"progression":2,"alt_value":30},
  {"type":"reps","movement":"Burpees","value":20,"unit":null,"weight":null,"notes":null,"start_seconds":180,"progression":2,"alt_value":null}]}]}

Exemple 7 — « FOR TIME 11' : 600 m Ski, puis 10 rounds de 4 burpees + 6 goblet squats + 8 KB swings, puis 300 m Run » (rounds répétés dans un For Time).
{"name":"Burn Fat – You go, I go","parts":[{"title":"For Time 11'","format":"for_time","cap_time":660,"rounds":null,"interval_seconds":null,"steps":[
  {"type":"distance","movement":"Ski","value":600,"unit":"m","weight":null,"notes":null,"repeat_count":null},
  {"type":"reps","movement":"Burpees","value":4,"unit":null,"weight":null,"notes":null,"repeat_count":10},
  {"type":"reps","movement":"Goblet squats","value":6,"unit":null,"weight":null,"notes":null,"repeat_count":10},
  {"type":"reps","movement":"KB swings","value":8,"unit":null,"weight":null,"notes":null,"repeat_count":10},
  {"type":"distance","movement":"Run","value":300,"unit":"m","weight":null,"notes":null,"repeat_count":null}]}]}`;

function prompt(today: string): string {
  return `Analyse cette image d'un workout fitness et extrais les informations. Réponds UNIQUEMENT avec un objet JSON valide, sans texte ni backticks, avec cette structure exacte:
{
  "name": "nom du workout (si visible dans l'image, sinon 'WOD ${today}')",
  "variants": null | [ { "label": "RX" | "Inter +" | "Inter" | ..., "parts": [ <mêmes parties que ci-dessous> ] } ],
  "parts": [
    {
      "title": "titre court de la partie (ex: \"AMRAP 15'\", \"Repos\") ou null",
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
          "notes": "infos supplémentaires si utile, sinon null",
          "intensity_reference": "vma" | "speed5k" | "speed10k" | "speed15k" | null,
          "intensity_percent": <pourcentage de la vitesse de référence (ex: 95), sinon null>,
          "rest_factor": <repos = temps de travail du bloc précédent × ce facteur (1 = même temps), sinon null>,
          "start_seconds": <emom seulement : seconde de l'intervalle où ce bloc démarre (« minutes 4-5 » d'un Every 5:00 => 180), sinon null>,
          "progression": <emom seulement : valeur ajoutée à ce bloc à chaque set réussi (« +2 cal / +2 burpees » => 2), sinon null>,
          "alt_value": <emom seulement : valeur de départ alternative quand le tableau donne H/F ou RX/Scaled (ex: 42/30 => value 42, alt_value 30), sinon null>,
          "repeat_count": <for_time seulement : N si ce step fait partie d'un groupe de rounds répété N fois (« x10 [4 burpees, 6 squats, 8 swings] » => N = 10 sur chacun des 3 steps), sinon null>
        }
      ]
    }
  ]
}
Niveaux (variantes) : si le tableau propose plusieurs niveaux de la MÊME séance (« RX », « INTER + », « INTER », « Scaled »…, chacun avec ses propres valeurs), remplis "variants" avec UNE entrée par niveau, dans l'ordre écrit, "label" = nom du niveau tel qu'écrit (sans emojis), et "parts" = les parties de CE niveau (valeurs et mouvements propres à ce niveau : « 7 Unbroken C2B » pour Inter +, « 5 Unbroken Butterfly C2B » pour Inter…). Dans ce cas "parts" à la racine vaut null. S'il n'y a qu'un seul niveau, "variants" vaut null et tu remplis "parts" comme d'habitude.
Règles de découpage en parties (le plus important):
- Une séance = une liste de PARTIES exécutées dans l'ordre. Une séance simple n'a qu'UNE partie.
- Dès que le tableau contient plusieurs blocs distincts (deux AMRAP, un AMRAP puis un For Time, « Partie A / Partie B », deux colonnes de séances), crée une partie par bloc, dans l'ordre de lecture (gauche puis droite, haut puis bas). Ne les fusionne JAMAIS dans une seule liste.
- Un repos écrit entre deux blocs (« REST 3' », « Rest 2:00 ») est une partie à part : format "intervals", rounds 1, un seul step type "time", movement "Repos", value en secondes, unit "s".
- Chaque partie garde son propre format et son propre cap_time (un « AMRAP 15' » = cap_time 900 pour CETTE partie).
Règles par format:
- "for_time" : séquence à finir le plus vite possible
- "amrap" : time cap avec objectif max de rounds / passages (« max de passages aux exercices et reps indiqués »)
- "emom" pour « Every X:XX x N », « EMOM », « E2MOM », « every X minutes » : rounds = N, interval_seconds = durée de X en secondes (ex: « Every 5:00 x 6 sets » => rounds 6, interval_seconds 300). Les steps sont TOUT ce qu'il faut faire pendant UN intervalle, dans l'ordre. Si le nombre de sets n'est PAS écrit (« as long as possible », « jusqu'à l'échec », « max de sets », « add X every set ») : rounds = null (la séance s'arrête au premier set raté) ; sinon rounds est TOUJOURS un nombre. Quand des minutes précises sont données (« min 1-2-3 » puis « min 4-5 » dans un Every 5:00), chaque step reçoit start_seconds (0 puis 180) ; la durée de chaque bloc n'est PAS fixée : le bloc suivant démarre à son heure même si le précédent est fini plus tôt
- Dans un "for_time" : « x10 rounds de [A, B, C] » entre un départ et une arrivée (ex. 600 m puis 10 rounds puis 300 m) => des steps dans l'ordre : le départ (repeat_count null), A, B, C consécutifs avec repeat_count = 10, puis l'arrivée (repeat_count null). Ne mets JAMAIS « x10 rounds » dans notes.
- "intervals" : répétitions de work/rest/rounds
Règles des steps:
- Pour les reps: type="reps", pas d'unit
- Pour les calories (rameur, ski, bike): type="reps", unit="cal"
- Pour les distances: type="distance", unit="km" ou "m" ou "mi"
- Pour les temps: type="time", unit="s" ou "min"
- Si deux valeurs hommes/femmes sont données (ex: 20/16 ou 8/10), prends la première pour value et indique « H/F : 20/16 » dans notes
- Si plusieurs niveaux sont proposés (RX, Inter +, Scaled...) : remplis "variants" (un par niveau) ; seules les simples variantes H/F d'une même valeur (20/16) restent dans notes
- Une annotation écrite d'une autre couleur sous ou à côté d'un nombre (ex. « 150 » avec « 120-110 » en rouge dessous) est une variante de niveau : le nombre principal est le niveau RX (valable pour tous), l'annotation est le niveau inférieur, souvent donné en hommes-femmes. Garde le nombre principal dans value et recopie la variante dans notes (« Inter : 120 H / 110 F »). Ne l'ignore jamais.
- Intensité en pourcentage (« 95 % vitesse 15 km », « 90 % de VMA », « @105 % allure 10 km ») : intensity_reference parmi "vma", "speed5k", "speed10k", "speed15k" et intensity_percent = le pourcentage. Ne calcule JAMAIS toi-même l'allure ou la vitesse : l'app la calcule avec les records du coureur.
- Repos « du même temps que la course » / « repos = temps de l'effort » : step type "time", movement "Repos", value 0, rest_factor 1 (0.5 pour la moitié, 2 pour le double). Un repos à durée écrite (« repos 1 min ») reste type "time" avec sa durée en secondes.
- Une répétition « 10 x 400 m » : crée UNE partie "intervals" avec rounds 10 et deux steps (la distance, puis le repos). Si chaque set est différent (set 1 : 800 m / 200 m, set 2 : 700 m / 300 m…), crée tous les blocs un par un, avec un repos entre les sets, rounds 1.
- « You go, I go » (relais à deux) : garde-le dans le nom de la séance
- Ignore les emojis, les titres décoratifs et le texte de présentation
- Si un cap time est indiqué (ex: "12 min AMRAP"), cap_time = 720
- Ne mets jamais de commentaires dans le JSON

${EXAMPLES}`;
}

// deno-lint-ignore no-explicit-any
function validatePart(part: any): string | null {
  if (!part || typeof part !== "object") return "partie vide";
  if (!FORMATS.includes(part.format)) return "format inconnu";
  if (!Array.isArray(part.steps) || part.steps.length === 0) return "aucune étape";
  for (const step of part.steps) {
    if (!STEP_TYPES.includes(step?.type)) return "type d'étape inconnu";
    if (typeof step.movement !== "string" || step.movement.trim() === "") return "mouvement manquant";
    // Un repos « = temps de travail » n'a pas de durée écrite : rest_factor la remplace.
    const hasRestFactor = typeof step.rest_factor === "number" && step.rest_factor > 0;
    if (typeof step.value !== "number" || !(step.value > 0 || (hasRestFactor && step.value >= 0))) return "valeur invalide";
  }
  return null;
}

// Accepte la réponse en parties (nouveau) ou « à plat » (ancien). Remplit les champs à plat avec la
// première partie : un client qui ne connaît pas encore `parts` reste fonctionnel.
// deno-lint-ignore no-explicit-any
function validate(dto: any): string | null {
  if (!dto || typeof dto !== "object") return "réponse vide";
  if (Array.isArray(dto.variants) && dto.variants.length > 1) {
    for (const variant of dto.variants) {
      if (typeof variant?.label !== "string" || !Array.isArray(variant.parts) || variant.parts.length === 0) return "niveau invalide";
      for (const part of variant.parts) {
        const problem = validatePart(part);
        if (problem) return problem;
      }
    }
    // Remplit les champs « à plat » avec le premier niveau : un client sans variantes reste fonctionnel.
    dto.parts = dto.variants[0].parts;
    const first = dto.parts[0];
    dto.format = first.format;
    dto.cap_time = first.cap_time ?? null;
    dto.rounds = first.rounds ?? null;
    dto.interval_seconds = first.interval_seconds ?? null;
    dto.steps = first.steps;
    return null;
  }
  dto.variants = null;
  if (Array.isArray(dto.parts) && dto.parts.length > 0) {
    for (const part of dto.parts) {
      const problem = validatePart(part);
      if (problem) return problem;
    }
    const first = dto.parts[0];
    dto.format = first.format;
    dto.cap_time = first.cap_time ?? null;
    dto.rounds = first.rounds ?? null;
    dto.interval_seconds = first.interval_seconds ?? null;
    dto.steps = first.steps;
    return null;
  }
  return validatePart(dto);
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
        max_tokens: 8000, // plusieurs niveaux / parties produisent un JSON plus long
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
