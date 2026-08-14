# TV Stream Server 🚀

A high-performance Node.js Vercel Serverless API that continuously verifies Live TV streams (HLS/M3U8) and filters out offline/dead channels in real-time.

## Features
- ⚡ **Fast Concurrent Verification**: Scans stream health asynchronously with short timeouts.
- 🚫 **Dead Link Filtering**: Automatically drops `404`, `502`, and expired stream URLs.
- 🌐 **CORS Enabled**: Ready for Mobile & Web clients (Flutter / React / Web).
- ☁️ **Vercel Serverless Ready**: 1-click zero-config deployment.

## Deployment on Vercel
```bash
npm install -g vercel
vercel --prod
```

## API Endpoint
`GET /api/channels`
Returns 100% verified online live TV channels.
