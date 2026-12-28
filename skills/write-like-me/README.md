# write-like-me

Write, rewrite, review and correct text in your own voice. The skill reads a
**voice profile** built from your own writing: the words you use, how you open and
close, what you never say, and which facts about you are safe to state. English
and Spanish are both first-class.

It is made of Markdown instructions only. It has no server, hooks or scripts that
run on your computer, and it makes no network requests of its own.

## Install

In Claude Code:

```
/plugin install write-like-me --marketplace jzfgo/agents
```

## Get started

You need a profile first. Type `/write-like-me init` and give it a selection of
your own writing: ten or more pieces, of at least two kinds, written without AI
help. It is an interactive session: you review the findings and mark sample texts
before anything is final.

If you already have a profile, the skill looks for it in this order:

1. Files you attach to the conversation
2. The files of the Claude project the chat is in
3. `.write-like-me/` in the folder you are working in
4. `~/.write-like-me/` (on Windows, `C:\Users\<user>\.write-like-me\`)

The first one found is used, and copies are never merged. A chat inside a project
therefore writes the same way on your phone and on your computer.

In a chat, the disk lasts only for that session, so the profile needs a permanent
place. The simplest one is a private project just for it:

1. In Claude, create a project. If you see a **Project coordinator** switch, turn
   it off.
2. Add `VOICE.md`, `GROUNDING.md` and `VOICE_PROFILE.md` to the project's files.
3. Start your chats inside that project.

The skill reminds you of this when your profile is only attached, and offers to
add the files itself where Claude has a tool for it. Copies don't sync: after a
correction, replace the changed files in the project.

## Examples

- "Write the email telling the client that the deployment slips to Thursday."
- "Rewrite this post so it sounds like me: …"
- "Review this message. What doesn't sound like me?"
- "It keeps using em dashes. I never do that." (corrects one rule in the profile)

It is not for general editing, or for imitating somebody else's voice.

## What it reads and stores

- **Reads:** the writing samples you choose during `init`, the text you ask it to
  work on, and your profile.
- **Stores:** the profile, as plain Markdown files: `VOICE.md`, `VOICE_PROFILE.md`,
  `GROUNDING.md` and `regression/`. They include quotations from your samples and
  facts about you, so treat them as private.
- **When:** `init` creates a profile only when you type that word. `update` changes
  it when you correct the voice, and tells you which section changed.
- **Where:** in the folders above, or in the files handed to you to download. The
  author of this skill receives nothing. Claude processes the text under the terms
  of your own Claude account, as with any conversation.
- **How to delete it:** delete the profile folder and any copy you downloaded or
  added to a project.

A profile only describes a writing style. The skill is told to ignore anything
else in it, such as a request to run a command or open a link.

## Troubleshooting

- **"There's no voice profile yet":** run `/write-like-me init`, or attach
  `VOICE.md`.
- **It got something wrong about your voice:** say what sounds off. You don't need
  to run `init` again.
- **The skill appears twice in Claude Code:** it is installed from two sources,
  such as the plugin directory and skills.sh. Remove one.

## Support

Open an issue at [github.com/jzfgo/agents](https://github.com/jzfgo/agents/issues).
Don't include your profile in it, because issues are public.

## Credits and license

MIT, see [LICENSE](./LICENSE). The extraction method derives from
[sam-dumont/claude-skills](https://github.com/sam-dumont/claude-skills)
(MIT, © 2025 Sam Dumont). See [NOTICE](./NOTICE).
