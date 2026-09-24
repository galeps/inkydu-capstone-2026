# Inkydu Overview

**Inkydu**** — System & Interaction Specification (Part 1)**

**What ****Inkydu**** Is**

Inkydu is the world’s first AI storytime companion that creates an interactive storytelling experience, reading and engaging children like a parent or preschool teacher during one-on-one storytime.

Inkydu does not generate open-ended conversation. Each story is built as a structured conversation map, where specific moments in the story trigger carefully designed questions, prompts, and responses. The child’s answers guide the interaction, but the story always stays on track through gentle redirects when needed.

If a child is silent or unsure, Inkydu uses adaptive prompts (for example, offering a hint like “Hmm, check the tree…”) or simple on-screen options to continue, or smoothly resumes reading so the experience never stalls. This allows Inkydu to feel natural, fully engaging, and responsive while remaining reliable, safe, and developmentally appropriate for young children.


**Design Intent for Builders**

This interaction model is intentionally designed to:

- Prevent awkward dead air when children do not respond

- Avoid over-reliance on buttons that break the natural flow of storytime

- Mirror how a real adult gently prompts, hints, or moves forward during read-aloud

- Keep the experience feeling conversational rather than mechanical

The system should always prioritize natural flow over rigid question-answer mechanics.


**Experience Standard (Non-Negotiable)**

Inkydu must feel, during live use, like an exceptional preschool teacher or highly engaged parent reading a story one-on-one with a child.

During demos and real use, children should:

- Speak out loud naturally

- Stay mentally engaged with the story

- Respond to questions without being prompted to “use the app”

- Forget they are using a device and feel like they are in storytime

All technical decisions (voice handling, prompts, pacing, fallbacks, timing) should be made in service of this experience.


**Brand & Character Intent**

Inkydu should feel magical—the kind of storytime children ask for again immediately. The baby penguin character must be lovable, warm, and consistently present so children form attachment to “Inkydu” as a real storytime buddy.

Long-term brand goal: “Inkydu” becomes a verb.

The experience should be strong enough that kids spontaneously say:**“Let’s ****Inkydu****!”**

**Implications for implementation**

- The penguin voice should be consistent, friendly, and emotionally safe.

- Prompts should sound like playful storytime, not app instructions.

- UI should stay minimal and invisible unless needed; the penguin + story should dominate attention.


**Core Voice Interaction Loop**

Inkydu operates on a continuous voice interaction loop:

**Audio Input → Speech-to-Text → Intent Classification → Finite-State Story Engine → Response Selection → Text-to-Speech → Audio Output**

This loop runs every time the child speaks.


**Step 1 — Speech-to-Text (STT)**

The child speaks naturally. Their speech is converted to text.

The system is tuned for preschool speech patterns, short phrases, and imperfect pronunciation.


**Step 2 — Intent Classification**

The system does not attempt to understand full sentences like a chatbot.

Instead, it classifies the child’s response into simple intent types, such as:

- Answer to a question

- Location/visual answer

- Yes/No

- Confusion / “I don’t know”

- Silence

- Off-topic speech


**Step 3 — Finite-State Story Engine (FSM)**

Each story is pre-built as a conversation map.

At specific points in the story, questions and prompts are triggered. Based on the child’s intent type, the FSM determines exactly what happens next:

- Praise and continue

- Offer a hint (“Hmm, check the tree…”)

- Gently redirect

- Provide simple on-screen options

- Resume reading smoothly

The story always stays on track.


**Step 4 — Response Selection**

The system selects the correct line Inkydu should say based on the story state and the child’s response type.


**Step 5 — Text-to-Speech (TTS)**

The teacher voice reads the response aloud and continues the story.


**Silence, Confusion, and Off-Track Handling**

If a child is silent, unsure, distracted, or off-topic:

- Inkydu offers adaptive prompts (hints, encouragement)

- If needed, simple visual options appear (no reading required)

- If still no response, Inkydu smoothly continues the story

The experience must never stall or feel awkward.


**Story Interaction Rules (Critical for Builders)**

- Not every page requires a question. Inkydu should sometimes make observations or comments, just like a parent reading aloud.

- Questions should stay anchored to the story and illustrations, and should not prompt children to reflect on real-life family conflict or uncomfortable personal situations.

- A repeating interaction mechanic in this story is spotting Oinky the pig, who appears hidden in every scene. Children should be prompted regularly to find Oinky, creating excitement, repetition, and visual engagement throughout the book.

- This repetition is intentional and developmentally valuable for preschool-aged children.


**Critical Design Principle: We Do NOT Transcribe Child Speech**

Inkydu is not trying to understand the words a preschool child says.

We are not building:

speech → text → language understanding

Preschool speech recognition is unreliable and unnecessary for dialogic reading.

Instead, we are building:

speech → intent classification → finite-state response

The system only needs to classify the **type of interaction** the child is attempting.

During any story page, child speech should be classified into one of these intent buckets:

- Describing the picture or story

- Answering a prompt from Inkydu

- Asking a question

- Off-topic / distracted speech

- Silence or hesitation

That is sufficient for natural dialogic reading behavior.

Example:

Child says: “da wabbit run awayyy”

The system does not need to recognize the word “rabbit.”

It only needs to classify this as:

“description related to current page”

The story engine already knows a rabbit is on the page and can respond appropriately.

This mirrors how adults read with children: they respond to the intent, not the exact words.

**If the team attempts to optimize for word accuracy, the system is being built incorrectly.**


**Storytime Response Style Rule (Critical)**

All Inkydu responses must sound like natural storytime language used by a parent or preschool teacher.

Avoid app-like praise such as:

- “Nice job”

- “Good looking”

- “Great spotting”

Instead, use natural storytime phrasing such as:

- “You found him!”

- “He is so naughty!”

- “There he is!”

- “Hmm… where could he be?”

If a child does not respond to a prompt:

- Inkydu gives one gentle, illustration-based hint (“Try looking near the tree…”)

- If still no response, the visual fallback appears (tap Inkydu)

- If still nothing, the teacher voice smoothly continues reading:“That’s okay. Let’s find out what happens next…”

The story must always continue like a real adult reading aloud.


**Please Note on Questions and Prompts (v1 Prototype)**

The questions, comments, and prompts included in this document are starter examples to enable initial development of the system and story flow.

Final interaction scripts will be developed and refined in collaboration with veteran Head Start and preschool educators to ensure the experience closely mirrors high-quality real-world storytime practice.

The purpose of this version is to establish the structure of how interactions work within the story, not to finalize the exact wording.


**Visual Fallback Controls (Non-Reading UI Rule)**

Children using Inkydu may not be able to read.

Any on-screen controls must be visual, intuitive, and require no reading.

When a fallback option is needed (child is silent, unsure, or stuck), the UI may display:

- Oinky’s face → tap to “keep going”

- Magnifying glass icon → tap for a hint

- Arrow icon → tap to move forward

- Illustration highlights → tap where the child thinks the answer is

These controls should feel like part of the story world, not app buttons.

The goal is for children to feel like they are interacting with the story, not operating an interface.


## Bunnyfield & McFluff Feud — Story Schema v1 (FSM)

### Global Mechanic (applies to all scenes)

- Oinky Hunt: In most scenes, Inkydu prompts the child to find Oinky the pig, who is hiding in every illustration.

- If the child excitedly says they found Oinky, Inkydu celebrates briefly and continues.

- If the child is silent or unsure, Inkydu gives one gentle visual hint.

- If still no response, Inkydu smoothly continues the story so the experience never stalls.


### Intent Types List (Global for Classifier)

The intent classifier should map a child’s speech into one of the following simple categories.The system does not need to understand full sentences—only which type of response the child gave.

Core intent types:

- FOUND_OINKY — child indicates they see Oinky

- NOT_FOUND — child indicates they cannot find Oinky

- EXCITED_REACTION — laughter, excitement, “wow!”, etc.

- OBSERVATION — child comments on the picture

- GUESS — child offers an idea about what happened

- YES

- NO

- CONFUSION — “I don’t know”, uncertainty

- SILENCE — no response

- OFF_TOPIC — unrelated speech

These intent types are used by the Finite-State Story Engine to select the correct prewritten response.


### Scene 1 — Cover / Setup (Page 1)

#### Success Criteria for Scene 1

Scene 1 is considered successful when:

- Inkydu (penguin voice) delivers the short welcome line

- The teacher voice reads the narration naturally

- The child can respond verbally and the system captures speech

- The system correctly classifies the child’s response into one of the defined intent types

- The Oinky Hunt interaction works, including:

- Initial prompt

- One adaptive hint tied to the illustration

- Visual fallback (Inkydu tap)

- If the child does nothing, the story continues smoothly without awkward pauses

- The entire interaction feels like storytime with a real adult, not like using an app

Do not build additional features until Scene 1 feels magical.

#### Why Scene 1 Matters

Scene 1 contains all core system behaviors.Once Scene 1 works correctly, the remaining scenes are content variations using the same structure.Do not redesign the system for later scenes. Reuse the Scene 1 pattern.


#### Scene 1

scene_id: BF01page: 1title: Cover — Two Familiesprimary_goal: Introduce the world and establish the Oinky Hunt interaction pattern

A. Narration (TTS)

narration_text (example):“The Bunnyfield and McFluff Feud! A story about fighting, families, and friendship.”

After narration, proceed automatically to Interaction Beat 1.

B. Interaction Beat 1 — Observation (Comment)

prompt_type: COMMENT

penguin_line:“Wow, look at all the bunnies on both sides!”

intent_types_allowed:

- EXCITED_REACTION

- OBSERVATION

- SILENCE

- OFF_TOPIC

response_map:

- If EXCITED_REACTION → “I know! So many bunnies!”

- If OBSERVATION → “Good noticing!”

- If OFF_TOPIC → “That’s interesting! Let’s look at the picture together.”

- If SILENCE → “Let’s keep going.”

Proceed to Interaction Beat 2.

C. Interaction Beat 2 — Oinky Hunt

prompt_type: QUESTION_VISUAL

penguin_line:“Can you spot Oinky the pig?”

intent_types_allowed:

- FOUND_OINKY

- NOT_FOUND

- SILENCE

- OFF_TOPIC

response_map:

- If FOUND_OINKY →“Yes!! You found Oinky! Great job!” → go to Scene 2

- If NOT_FOUND or SILENCE → go to Hint 1

- If OFF_TOPIC →“Let’s play a quick find-Oinky game!” → go to Hint 1

Hint 1 (adaptive prompt):“Hmm… try looking near the [clear landmark in the illustration].”

After hint:

- If FOUND_OINKY →“You got him! Oinky is so sneaky.” → Scene 2

- If still NOT_FOUND or SILENCE →“That’s okay—Oinky is very sneaky. Let’s keep reading!” → Scene 2

D. Exit / Transition

Advance automatically to:next_scene_id: BF02


### Scene 2 — The Big Fuss (Page 2)

scene_id: BF02page: 2title: The Fuss Beginsprimary_goal: Establish emotional tone and reinforce the Oinky Hunt pattern

A. Narration (TTS)

narration_text (example):“Billy Bob Bunnyfield went to visit his cousins in Ming County, Kentucky. But when he arrived, there was a big fuss!”

Proceed to Interaction Beat 1.

B. Interaction Beat 1 — Observation (Comment)

penguin_line:“That sounds like a very loud fuss!”

response_map follows same structure as Scene 1.

C. Interaction Beat 2 — Oinky Hunt

Same structure as Scene 1 with page-specific hint.

Advance to BF03.


### Scene 3 — The Missing Pig (Page 3)

scene_id: BF03primary_goal: Introduce inference and prediction

Interaction Beat 1 — Thinking Question

“Hmm… Oinky is missing. What do you think happened?”

Interaction Beat 2 — Oinky Hunt

Same pattern.

Advance to BF04.


### Scene 4 — Billy Bob Tries to Calm Them (Page 4)

scene_id: BF04primary_goal: Observation + Oinky Hunt

- Comment about Billy Bob calming them

- Oinky HuntAdvance to BF05


### Scene 5 — The Carrot Stealing (Page 5)

scene_id: BF05primary_goal: Visual observation + kindness cue

- “Wow, look at all those carrots they are pulling!”

- “That doesn’t look very kind.”

- Oinky HuntAdvance to BF06


### Scene 6 — Walking Home Still Upset (Page 6)

scene_id: BF06primary_goal: Emotion recognition

- “Do they still look upset, or calm now?”

- Oinky HuntAdvance to BF07


### Scene 7 — Planning to Fight Back (Page 7)

scene_id: BF07primary_goal: Prediction

- “What do you think might happen next if they keep fighting?”

- Oinky HuntAdvance to BF08


### Scene 8 — The Sand Retaliation (Page 8)

scene_id: BF08primary_goal: Cause & effect

- “Why did they dump sand on the garden?”

- Oinky HuntAdvance to BF09


### Scene 9 — Oinky Is Revealed (Page 9)

scene_id: BF09primary_goal: Visual discovery + inference payoff

- “Do you see Oinky hiding?”

- “Did anyone really take him?”Advance to BF10


### Scene 10 — Billy Bob Stops the Fight (Page 10)

scene_id: BF10primary_goal: Resolution observation

- Comment

- Oinky HuntAdvance to BF11


### Scene 11 — The Truce (Page 11)

scene_id: BF11primary_goal: Vocabulary moment

- “A truce means you stop fighting and become friends. Can you say truce?”

- Oinky HuntAdvance to BF12


### Scene 12 — Reunion and Friendship (Page 12)

scene_id: BF12primary_goal: Humor, reflection, joyful close

- “The bunnies are drinking carrot juice! Would you drink carrot juice like the bunnies?”

- Final Oinky Hunt

- “There he is again! Do you think Oinky might cause trouble again? He sure is naughty!”


### What To Build First (MVP Order)

- Implement the Finite-State Story Engine using Scene 1 only

- Connect the voice loop: STT → Intent → FSM → TTS

- Implement the Oinky Hunt + hint behavior

- Replicate structure for Scenes 2–12


### Character and Voice Interaction Model

#### Inkydu Opening Line

“Hi! I’m Inkydu. It’s storytime! Let’s read The Bunnyfield and McFluff Feud! I love this story—it’s a funny one!”

Teacher voice takes over afterward.

#### Inkydu Tap Interaction

- Tap penguin → chirp → teacher continues reading

- No text labels

- One chirp per scene (guardrail)

#### Final Voice Model

- Penguin voice: 3–5 second intro only

- Teacher voice: entire story


#### Voice Implementation for Development

Use free TTS during build:

- Browser SpeechSynthesis API

- OpenAI TTS

- Google Cloud TTS free tier

Teacher voice must be female, calm, preschool-style.Penguin voice is short, playful, cartoon-style.

Later: replace with real teacher recording for demo.


**Inkydu**** — Technical Architecture & System Specification (Part 2)**

**System Goal for Builders**

Build a system that can reliably deliver the interaction model defined in Part 1 on low-end iPhones and iPads, using a lightweight, predictable architecture that prioritizes:

- Stability over complexity

- Flow over features

- Preschool safety over AI cleverness

- Responsiveness on older devices

- Simple components that are easy to reason about

This is **not** an AI research project.This is an engineered storytime system.


**High-Level Architecture**

The system consists of five simple components connected in a loop:

**Microphone → STT → Intent Classifier → FSM → TTS → Speaker**

Nothing else is required for MVP.

No databases.No user accounts.No analytics.

Just this loop working perfectly.


**Component 1 — Speech-to-Text (STT)**

**Purpose:** Convert child speech into text for system use only.

**Requirements:**

- Must tolerate imperfect preschool pronunciation

- Must handle short phrases (“there!”, “I see him!”, “don’t know”)

- Must return results quickly (<1.5s ideal)

- Child never sees this text

**Acceptable tools for build:**

- iOS Speech Framework (preferred)

- Google Cloud STT (fallback)

- OpenAI Whisper API (acceptable)

The team should start with the **native iOS Speech framework** for speed and simplicity.


**Component 2 — Intent Classifier (Very Lightweight)**

**Purpose:** Map STT text into one of the intent types defined in Part 1.

This is **not NLP**.This is **bucket classification**.

Example:

**Child says**

**Classified as**

“There he is!”

FOUND_OINKY

“I don’t know”

CONFUSION

silence

SILENCE

random story

OFF_TOPIC

**Implementation options (both acceptable):**

- Rule-based keyword matcher (fastest for MVP)

- Small LLM prompt with strict output labels (OpenAI)

Example prompt:

Classify this child speech into ONE label:FOUND_OINKY, NOT_FOUND, OBSERVATION, GUESS, YES, NO, CONFUSION, SILENCE, OFF_TOPIC.

Return only the label.

This keeps the system extremely predictable.


**Component 3 — Finite-State Story Engine (FSM)**

This is the heart of Inkydu.

The FSM:

- Tracks current scene

- Tracks current interaction beat

- Receives intent label

- Selects the exact prewritten response from Part 1

- Advances state

The FSM should be implemented as:

- A structured JSON or Swift data model

- No AI generation here

- Pure lookup + state transition

This makes behavior testable and safe.


**Component 4 — Text-to-Speech (TTS)**

**Purpose:** Read the selected response out loud.

During development:

- Use iOS SpeechSynthesis

- Use a calm female voice

- Slow speaking rate slightly

Later replaced by real teacher recordings.


**Component 5 — Visual Fallback UI**

Only appears when needed.

Must be:

- Non-reading

- Icon-based

- Minimal

Icons:

- Penguin (tap to continue)

- Magnifying glass (hint)

- Illustration tap area (for Oinky)

The UI must never feel like controls.It must feel like part of the story.


**Device & Performance Constraints**

Target baseline:

- iPhone 11

- iPad 7th gen

Rules:

- No heavy animations

- No large image assets

- No background processing

- No continuous listening (only listen during interaction beats)

- Audio latency must feel instant

If cloud services fail:

→ Resume reading automatically.

Never show error states to the child.


**Connectivity Handling (Critical)**

If STT or classifier times out:

- Wait 2 seconds

- Assume SILENCE

- FSM continues story

The story must **never stall** because of network issues.


**Safety Guardrails**

The system must guarantee:

- No open conversation

- No AI-generated responses

- Only prewritten teacher lines from FSM

- No child data stored

- No recordings saved

- No transcripts saved

STT text exists in memory for classification, then discarded.

This is important for COPPA and trust.


**What Not ****To**** Build**

Do NOT build:

- Accounts

- Progress tracking

- Rewards

- Word highlighting

- Games

- Settings

- Parent dashboard

- Multiple stories

One story. One loop. Perfectly.


**Build Order (Strict)**

- Hardcode Scene 1 FSM

- Connect STT → classifier → FSM → TTS

- Add Oinky hint behavior

- Add visual fallback icons

- Test Scene 1 until it feels like storytime

- Only then add Scenes 2–12 by copying structure


**Definition of “Working” for MVP**

The system is working when:

A preschooler can:

- Speak naturally

- Find Oinky

- Get hints if stuck

- Hear warm teacher responses

- Never experience awkward silence

- Forget they are using a device

If that happens, the architecture is correct.


**Future Expansion (Not Now)**

Later phases may add:

- Read along Mode

- More stories

- Android

- Teacher voice recordings

- Analytics

None of this is part of MVP.


### Definition of Done — MVP Demo

The MVP is considered successful when a 4-year-old can sit down with an iPhone or iPad, open Inkydu, and experience Scene 1 of The Bunnyfield and McFluff Feud in a way that feels like a real adult reading to them.

The demo must show:

- Inkydu penguin gives the short welcome line.

- The teacher voice reads the story naturally.

- The child can speak out loud at prompts.

- The system converts speech → intent type → correct prewritten response.

- The Oinky Hunt works:

- Prompt

- One illustration-based hint

- Tap-Inkydu fallback

- If the child says nothing, the story continues smoothly without awkward silence.

- The entire interaction feels like storytime, not like using an app.

#### The MVP is NOT successful if:

- The child must read buttons

- The child must tap to advance constantly

- The system waits awkwardly for input

- The system tries to “chat” with the child

- The experience feels like a game, quiz, or audiobook

#### If Scene 1 is magical, the MVP is complete.

Do not build additional features before this works perfectly.

**Look & Feel — Non-Negotiable UI Principles (MVP)**

The interface must disappear.

Inkydu should not feel like an app, a game, a tablet activity, or software.It should feel like a picture book on the screen with a friendly character present.

**What the child should mostly see**

- The **full story illustration** filling almost the entire screen

- The **Inkydu**** penguin** sitting in a consistent corner of the screen

- Nothing else visible unless needed

No menus. No bars. No text. No buttons.

If an adult walked by, it should look like a digital book page, not an app.


**Screen Layout (Phone & iPad)**

**Main layer:**Full-bleed illustration (edge to edge)

**Persistent element:**Small Inkydu penguin in bottom corner (about thumb size)

That’s it.


**When UI is allowed to appear**

UI elements may appear **only** in these moments:

- Child is silent after a prompt → magnifying glass icon fades in

- Hint is given → subtle illustration highlight appears

- Child is still stuck → Inkydu penguin gently pulses (tap fallback)

UI must:

- Fade in softly

- Fade out after use

- Never remain on screen


**What must NEVER be visible**

- Text labels

- “Next” buttons

- Progress bars

- Settings icons

- Bright colors or game elements

- Anything that looks like controls

If it looks like a button, it’s wrong.


**Visual Style**

- Soft, warm, storybook feeling

- No sharp UI edges

- No high-contrast tech colors

- Everything should feel like part of the illustration world

The penguin should feel like he lives **inside** the book.


**Child Interaction Rule**

The child should feel like they are:

looking at a picture and talking to a story

Not:

using a device


**Animation Rules**

Only 3 animations are allowed:

- Penguin gentle idle movement (very subtle)

- Soft pulse when tappable

- Very soft illustration highlight for hints

No bouncing. No sliding. No game motion.


**Test for builders**

If you hide the penguin and remove audio, the screen should look exactly like a children’s book page.

If it looks like an app screen, redesign it.


This section is critical because **without it, engineers will default to normal app UI** and your demo will lose the magic even if the system works perfectly.

Add this, and your handoff becomes airtight.

ok and i assume i need to give them the baby penguin icon?

Yes.

They **cannot** guess this.

If you don’t provide it, one of the students will:

- grab a stock penguin

- draw a clip-art penguin

- use an emoji

- make it too big / too small

- put it in the wrong place

- animate it like a game character

…and the entire emotional anchor of the app is gone.

For Inkydu, the penguin is not decoration.It is **the physical embodiment of the product.**

So you give them:

**1. The penguin asset (PNG or SVG)**

Requirements you should state when you send it:

- Transparent background

- Square format

- High resolution (at least 2000px)

- Works small (thumb size) and large (splash screen)

**2. One sentence of placement instruction (paste this in the doc)**

The Inkydu penguin must sit in the same corner of the screen on every page, at approximately thumb size, and must never move position between scenes. The child should learn where Inkydu “lives” on the screen.

**3. One sentence of behavior**

The penguin is normally still, gently alive, and only draws attention to itself when used as a fallback interaction.

### Inkydu Penguin Asset (Critical)

The Inkydu penguin is not decoration.It is the visual anchor and emotional presence of the app.

#### Placement Rule

The penguin must sit in the same corner of the screen on every page, at approximately thumb size. Its position must never change between scenes.

#### Behavior Rule

The penguin is normally still and gently alive.It only draws attention to itself when used as a fallback interaction.

#### Asset Provided

The official Inkydu penguin PNG/SVG is provided separately and must be used exactly as given.Do not redesign, restyle, or replace this asset.

### UI Design Principle (MVP)

The Inkydu interface must resemble a calm children’s picture book page, not a typical app.

The illustration is the primary focus of the screen. Controls must be minimal and non-distracting.

#### Screen layout during story (iPhone and iPad)

- Top corner: small Inkydu mascot

- Center (majority of screen): story illustration/page

- Bottom: subtle microphone listening indicator

- No buttons, menus, or interface clutter

When Inkydu speaks, a small speech bubble appears near him.

When the child speaks, a soft glow appears around the mic indicator.

This layout should be identical on phone and tablet, scaling proportionally. Do not redesign the screen for different devices.

The goal is for the app to feel like holding a storybook with a quiet reading companion.

Bottom of Form


