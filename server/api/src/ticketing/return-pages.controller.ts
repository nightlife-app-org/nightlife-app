import { Controller, Get, Header, Query } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { ApiExcludeController } from '@nestjs/swagger';
import { SkipThrottle } from '@nestjs/throttler';
import { Public } from '../auth/decorators.js';
import type { Env } from '../config/env.js';

const page = (title: string, body: string, deepLink: string) => `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${title}</title>
<style>
body{margin:0;min-height:100vh;display:grid;place-items:center;background:#0b0b10;color:#f5f5fa;font:16px/1.5 system-ui,sans-serif;text-align:center}
main{padding:32px;max-width:420px}h1{font-size:24px;margin:0 0 8px}p{color:#a0a0b4}
a{display:inline-block;margin-top:24px;padding:14px 28px;border-radius:14px;background:#a855f7;color:#0b0b10;font-weight:700;text-decoration:none}
</style></head>
<body><main><h1>${title}</h1><p>${body}</p><a href="${deepLink}">Back to the app</a></main></body></html>`;

/**
 * Where Stripe sends the browser after checkout or payout onboarding. The
 * app is the source of truth (webhooks confirm payment); these pages only
 * hand the user back to it.
 */
@ApiExcludeController()
@Public()
@SkipThrottle()
@Controller({ version: '1' })
export class ReturnPagesController {
  constructor(private readonly config: ConfigService<Env, true>) {}

  private get scheme() {
    return this.config.get('APP_SCHEME', { infer: true });
  }

  @Get('checkout/return')
  @Header('content-type', 'text/html; charset=utf-8')
  @Header('cache-control', 'no-store')
  checkout(@Query('result') result?: string) {
    return result === 'success'
      ? page(
          'Payment received',
          'Your tickets will appear in the Tickets tab in a few seconds.',
          `${this.scheme}://app/tickets`,
        )
      : page(
          'Checkout cancelled',
          'No payment was taken. Head back to the app to pick different tickets.',
          `${this.scheme}://app/tonight`,
        );
  }

  @Get('payouts/return')
  @Header('content-type', 'text/html; charset=utf-8')
  @Header('cache-control', 'no-store')
  payouts(@Query('result') result?: string) {
    return result === 'done'
      ? page(
          'Payout details saved',
          'Stripe is reviewing your details. Paid tickets unlock once it approves them.',
          `${this.scheme}://app/profile`,
        )
      : page(
          'Link expired',
          'Start payout setup again from the app.',
          `${this.scheme}://app/profile`,
        );
  }
}
