#!/bin/sh
# Landing page → plain.jaybulb.com. Screenshots are copied in, not linked, so the
# deploy stays one folder.
cd "$(dirname "$0")/.." && cp brand/tokens.css landing/tokens.css && mkdir -p landing/screenshots && cp screenshots/*.png screenshots/*.webp landing/screenshots/ && cp brand/icon.svg landing/
env -u CLOUDFLARE_API_TOKEN npx wrangler deploy
