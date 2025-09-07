# n8n + Slack (seriandsoru) Automations

This repo scaffolds an n8n-based automation stack that connects a Slack workspace ("seriandsoru") to an LLM (ChatGPT via OpenAI) and local files. Each Slack channel can map to a separate automation.

Sections:
- Quick start
- Dev/Prod environments
- First automation (Q&A) flow in n8n
- Slack app setup (Socket Mode)
- Configuration
- Version control strategy
 - Run commands

## Quick start (no Docker)

1) Install prerequisites on macOS:
- Node.js 20+ (use nvm/fnm)
- n8n CLI: `npm install -g n8n`
- Slack workspace admin access
- OpenAI API key

2) Create env files from templates and fill values:
- `cp env/.env.example env/.env.dev`
- `cp env/.env.example env/.env.prod`

3) Install gateway deps:
- `cd slack-gateway && npm install && cd ..`

4) Start dev processes:
- Make scripts executable: `chmod +x scripts/*.sh`
- `bash scripts/start-dev.sh`
- n8n UI at http://localhost:5678

5) Build the Q&A workflow (see section below) and test in your dev Slack channel.

To stop: `bash scripts/stop.sh dev`

To run prod locally: `bash scripts/start-prod.sh`

## Dev/Prod environments

Use separate env files, configs, and Slack apps:
- Dev: `env/.env.dev`, `config/config.dev.yaml`, Slack app "seriandsoru-bot-dev" installed in test channels
- Prod: `env/.env.prod`, `config/config.prod.yaml`, Slack app "seriandsoru-bot" installed in production channels

Run commands (no Docker):
- Dev: `bash scripts/start-dev.sh` (stop with `bash scripts/stop.sh dev`)
- Prod: `bash scripts/start-prod.sh` (stop with `bash scripts/stop.sh prod`)

## First automation (Q&A) flow in n8n

Goal: Messages in a specific Slack channel trigger a ChatGPT-backed answer.

High-level nodes:
- Webhook (POST `/webhook/slack-inbound`)
- Function (optional: guardrails/route)
- HTTP Request to OpenAI Chat Completions
- HTTP Request to Slack `chat.postMessage` (reply back in the same channel; optionally thread)

Step-by-step (UI):
1) Create credentials (optional): If you prefer env usage, skip and read headers from env in nodes.
2) Add a Webhook node:
   - HTTP Method: POST
   - Path: `slack-inbound`
   - Respond: 200 OK (immediate)
3) Extract fields from incoming JSON (from Slack gateway): `text`, `channel`, `thread_ts`.
4) Add HTTP Request node to OpenAI:
   - URL: `https://api.openai.com/v1/chat/completions`
   - Method: POST
   - Headers:
     - `Authorization: Bearer {{$env.OPENAI_API_KEY}}`
     - `Content-Type: application/json`
   - Body (JSON):
{
  "model": "{{$env.OPENAI_MODEL || 'gpt-4o-mini'}}",
  "temperature": 0.2,
  "messages": [
    {"role": "system", "content": "You are a concise helpful assistant."},
    {"role": "user", "content": {{$json["text"]}} }
  ]
}
   - Parse response and map `choices[0].message.content`.
5) Add HTTP Request node to Slack `chat.postMessage`:
   - URL: `https://slack.com/api/chat.postMessage`
   - Method: POST
   - Headers:
     - `Authorization: Bearer {{$env.SLACK_BOT_TOKEN}}`
     - `Content-Type: application/json`
   - Body (JSON):
{
  "channel": {{$json["channel"]}},
  "text": {{$node["OpenAI"].json["choices"][0]["message"]["content"]}},
  "thread_ts": {{$json["thread_ts"] || $json["ts"]}}
}
6) Activate the workflow.

Note: The Slack gateway only forwards allowed channel messages and strips the bot mention if `MENTION_REQUIRED=true`.

## Slack app setup (Socket Mode)

Create two Slack apps (recommended):
- Dev app: `seriandsoru-bot-dev`
- Prod app: `seriandsoru-bot`

For each app:
- Enable Socket Mode
- Install to workspace `seriandsoru`
- Scopes:
  - `app_mentions:read`, `channels:history`, `channels:read`
  - `chat:write`, `im:history` (if using DMs), `groups:history` (if using private channels)
- Retrieve tokens:
  - Bot token: `xoxb-...`
  - App-level token (Socket Mode): `xapp-...`
- Invite the bot user to target channels.
- Note channel IDs (e.g., `C0123456`) for the `ALLOWED_CHANNELS` list.

## Configuration

- Env (secrets) -> `env/.env.dev` or `env/.env.prod`:

# Slack
SLACK_BOT_TOKEN=xoxb-...
SLACK_APP_LEVEL_TOKEN=xapp-...
ALLOWED_CHANNELS=C0123456,C0ABCDEF   # comma-separated channel IDs
MENTION_REQUIRED=true                 # require @mention to trigger
FORWARD_URL=http://localhost:5678/webhook/slack-inbound

# OpenAI
OPENAI_API_KEY=sk-...
OPENAI_MODEL=gpt-4o-mini

# Paths and time
SERIANDSORU_PATH=/absolute/path/to/seriandsoru
TZ=America/Los_Angeles

# n8n
N8N_ENCRYPTION_KEY=generate-a-long-random-string
N8N_BASIC_AUTH_ACTIVE=false
N8N_PORT=5678

- App config (non-secrets) -> `config/config.dev.yaml` or `config/config.prod.yaml`:

core:
  env: dev
  timezone: America/Los_Angeles

slack:
  workspace: seriandsoru
  channels:
    - id: C0123456
      name: qna-dev
      automation: qna

automations:
  qna:
    mention_required: true
    response_style: concise
    tools_enabled: []

tools:
  mounts:
    - name: seriandsoru
      path: /mnt/seriandsoru
      access: read
      include_globs: ["**/*.md", "**/*.txt"]
      exclude_globs: ["**/.git/**", "**/node_modules/**"]

## Version control strategy

Track:
  - `slack-gateway/`, `workflows/` (exported n8n JSON), `config/config.example.yaml`, `env/.env.example`, `README.md`
Ignore (see `.gitignore`):
  - Entire `env/` and `config/` folders, except the example templates (`env/.env.example`, `config/config.example.yaml`)
Provide templates:
  - `env/.env.example` and `config/config.example.yaml` as canonical references
Workflow exports:
  - Export from n8n into `workflows/` and commit changes
  - Import via n8n CLI or UI during deploy

Tips:
- Use two Slack apps (dev/prod) with distinct tokens.
- Consider protecting `main` and using PRs for workflow updates.

If you want to export/import workflows via CLI (no Docker):
- Export (all): `n8n export:workflow --all --output ./workflows`
- Import: `n8n import:workflow --input ./workflows`

---

Once you confirm channel IDs and the absolute path to `seriandsoru`, fill the env/config files and start the dev processes. Then we can add file-search/RAG features next.

## Dev → Prod with a single PR

- Branching:
  - Work off `dev` branch; open PRs into `main` for prod deploy.
- Track only code/templates:
  - Commit `slack-gateway/`, `workflows/` (exported JSON), `README.md`, and `*.example` files.
  - Do NOT commit `env/.env.*` or `config/*.yaml` (real values).
- Update flows:
  - After changes on dev n8n, export workflows to `workflows/` and commit.
  - Open PR; once merged to `main`, import workflows into prod n8n.
- Deploy locally:
  - Prod machine: pull `main`, run `bash scripts/start-prod.sh` (or restart if running).
