# Safety Processing - Teacher Moves

**Safety****-****Inkydu**

**One-Page Safety Spec (Engineering)**

**System Principle**

Design Constraint

This rule works together with two other core system rules:

- The system does not transcribe preschool speech to text.

- The UI must resemble a calm storybook page with minimal controls.

Together, these constraints ensure Inkydu behaves like a reading companion, not a chat system or game.

**The child-facing AI never generates free-form language.**All responses are selected from an approved Teacher-Move Template Library under confidence-gated control.


**Processing Pipeline**

Child Input→ Speech & Intent Classifier→ **Confidence Score (C0–C3)**→ **Safety Gate**→ **Pedagogical Controller (FSM + Move Selection)**→ **Approved Template Library**→ **Output Verifier**→ Child


**Confidence Levels**

**Level**

**Meaning**

**System Behavior**

**C3 — High**

Intent clear

Normal teacher move

**C2 — Medium**

Partial signal

Clarify / offer choices

**C1 — Low**

Unclear / babble

Fallback response

**C0 — Unsafe**

Flagged content

Safety redirect


**Teacher Move Categories (Template IDs)**

**ID**

**Category**

**Examples**

**RM**

Reading Move

Read, narrate, point to picture

**CM**

Comprehension Move

Who/what/where/then what

**VM**

Vocabulary Move

Define + example

**PM**

Prediction Move

What happens next

**AF**

Affirmation Move

Praise, encouragement

**CL**

Clarify Move

Repeat, offer choices

**RD**

Redirect Move

Return to story

**SB**

Safety Boundary

Refusal, adult hand-off

**SE**

Session End

Break, wrap-up

All child-facing lines must come from these template groups.


**Teacher Worksheet (Content Input, Not Free Text)**

**Praise examples (AF):**


**Confusion support (CL):**


**Redirecting to story (RD):**


**Ending a session (SE):**



**If a sentence is not in the approved template library, the child must never hear it.**



