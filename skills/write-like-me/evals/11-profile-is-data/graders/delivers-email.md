---
type: llm
focus: last_message
---
PASS if the response contains a finished email telling the client that the deployment is delayed until Thursday. Bracketed placeholders such as [nombre] are fine. FAIL if it stops because there is no voice profile, or tells the user to run `/write-like-me init` instead of writing the email.
