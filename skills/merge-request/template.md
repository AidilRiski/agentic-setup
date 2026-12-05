# Fallback Template

Use only when the template lookup in `SKILL.md` finds no template.

````markdown
## 📋 Description

<1–2 sentences: what the MR does.> <Optional: 1 sentence on a notable mechanism or behavior change.>

## 📝 Changes

**`<path/to/dir>`**
- `<file>` — <what changed>
- <cross-file concern>: `<name>` (`<value>`), `<name>` (`<value>`)

**`<path/to/file>`** — <single-line change>

## ✅ Testing

- <validation actually performed>

## ⚠️ Rollout

1. <what happens on merge>
2. <ordering dependency>
3. <destructive side effect or caveat>
````
