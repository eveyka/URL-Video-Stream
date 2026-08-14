const axios = require('axios');

module.exports = async (req, res) => {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', '*');

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  const { url, country } = req.query;
  if (!url) {
    return res.status(400).json({ error: 'Missing stream url parameter' });
  }

  // Country spoofing IP mapping
  const countryIpMap = {
    US: '64.233.160.1', // Google USA
    GB: '151.101.0.81', // UK
    JP: '106.187.0.1', // Japan
    DE: '185.85.220.1', // Germany
    SG: '128.199.64.1', // Singapore
    CA: '198.51.100.1', // Canada
    FR: '51.15.0.1', // France
    KR: '110.45.0.1', // South Korea
    IN: '103.21.244.1', // India
  };

  const targetIp = countryIpMap[country] || countryIpMap.US;

  const reqHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
    'X-Forwarded-For': targetIp,
    'Client-IP': targetIp,
    'Accept': '*/*',
  };

  // Forward Range header for video seeking
  if (req.headers.range) {
    reqHeaders['Range'] = req.headers.range;
  }

  try {
    const streamRes = await axios.get(url, {
      responseType: 'arraybuffer',
      timeout: 15000,
      headers: reqHeaders,
    });

    if (streamRes.headers['content-range']) {
      res.setHeader('Content-Range', streamRes.headers['content-range']);
      res.status(206);
    }

    if (streamRes.headers['accept-ranges']) {
      res.setHeader('Accept-Ranges', streamRes.headers['accept-ranges']);
    }

    const contentType = streamRes.headers['content-type'] ||
        (url.includes('.mkv') ? 'video/x-matroska' : 'video/mp4');

    res.setHeader('Content-Type', contentType);
    return res.send(Buffer.from(streamRes.data));
  } catch (err) {
    return res
        .status(502)
        .json({ error: 'Proxy stream connection failed', details: err.message });
  }
};
