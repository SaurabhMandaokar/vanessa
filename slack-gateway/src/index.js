import { App, LogLevel } from '@slack/bolt';
import axios from 'axios';

const forwardUrl = process.env.FORWARD_URL || 'http://localhost:5678/webhook/slack-inbound';
const allowedChannels = (process.env.ALLOWED_CHANNELS || '')
  .split(',')
  .map((s) => s.trim())
  .filter(Boolean);
const mentionRequired = (process.env.MENTION_REQUIRED || 'true').toLowerCase() === 'true';

if (!process.env.SLACK_BOT_TOKEN || !process.env.SLACK_APP_LEVEL_TOKEN) {
  console.error('Missing SLACK_BOT_TOKEN or SLACK_APP_LEVEL_TOKEN');
  process.exit(1);
}

const app = new App({
  token: process.env.SLACK_BOT_TOKEN,
  appToken: process.env.SLACK_APP_LEVEL_TOKEN,
  socketMode: true,
  logLevel: LogLevel.INFO,
});

app.event('message', async ({ event, context, logger }) => {
  try {
    // Ignore bot messages and thread broadcasts, keep file_share subtype messages
    if (event.subtype && event.subtype !== 'file_share') return;
    if (event.bot_id) return;

    const channel = event.channel;
    if (allowedChannels.length && !allowedChannels.includes(channel)) {
      return;
    }

    let text = event.text || '';
    const botUserId = context.botUserId;
    const mentioned = botUserId ? text.includes(`<@${botUserId}>`) : false;
    if (mentionRequired && !mentioned) return;
    if (mentioned) {
      text = text.replace(new RegExp(`<@${botUserId}>`, 'g'), '').trim();
    }

    const payload = {
      type: 'message',
      channel,
      text,
      user: event.user,
      ts: event.ts,
      thread_ts: event.thread_ts || null,
      team: context.teamId,
      raw: event,
    };

    await axios.post(forwardUrl, payload, { timeout: 10_000 });
  } catch (err) {
    logger.error(err);
  }
});

(async () => {
  await app.start();
  console.log('Slack gateway running (Socket Mode).');
})();
