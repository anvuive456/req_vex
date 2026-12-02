import asyncio
import json
import sys
import threading
import zlib

from mitmproxy import ctx

PREVIEW_LIMIT = 8192


def running():
    loop = asyncio.get_running_loop()

    def watch_parent():
        # The pipe closes on Stop capture and when the desktop app exits.
        sys.stdin.buffer.read(1)
        loop.call_soon_threadsafe(ctx.master.shutdown)

    threading.Thread(target=watch_parent, daemon=True).start()
    print("RVX_READY", flush=True)


def preview(message):
    if not message or not message.raw_content:
        return ""
    content = message.raw_content
    encoding = message.headers.get("content-encoding", "").lower()
    if encoding in ("gzip", "deflate"):
        try:
            window = zlib.MAX_WBITS + 16 if encoding == "gzip" else zlib.MAX_WBITS
            content = zlib.decompressobj(window).decompress(content, PREVIEW_LIMIT + 1)
        except zlib.error:
            pass
    sample = content[:PREVIEW_LIMIT]
    try:
        rendered = sample.decode("utf-8")
    except UnicodeDecodeError:
        rendered = sample.hex(" ")
    return rendered + (" …" if len(content) > PREVIEW_LIMIT else "")


def headers(message):
    if not message:
        return ""
    return "\n".join(f"{k}: {v}" for k, v in message.headers.items(multi=True))


def emit(flow):
    req, res = flow.request, flow.response
    client = flow.client_conn.peername
    server = flow.server_conn.peername
    duration = None
    if res and res.timestamp_end:
        duration = round(1000 * (res.timestamp_end - req.timestamp_start))
    fields = {
        "id": flow.id,
        "method": req.method,
        "url": req.pretty_url,
        "scheme": req.scheme,
        "protocol": req.http_version,
        "code": res.status_code if res else None,
        "mime": res.headers.get("content-type", "") if res else "",
        "websocket": req.headers.get("upgrade", "").lower() == "websocket" or bool(flow.websocket),
        "local": client[0] if client else "",
        "port": client[1] if client else 0,
        "remote": server[0] if server else "",
        "size": len(res.raw_content or b"") if res else 0,
        "duration": duration,
        "requestHeaders": headers(req),
        "responseHeaders": headers(res),
        "requestBody": preview(req),
        "responseBody": preview(res),
        "error": str(flow.error) if flow.error else "",
    }
    print("RVX " + json.dumps(fields), flush=True)


request = emit
response = emit
error = emit
