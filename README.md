# req_vex

Req Vex is a local desktop API client for Windows and macOS.

On Windows, building from source requires Microsoft NuGet CLI (`nuget.exe`) on
`PATH`. The HTML response preview uses the Microsoft Edge WebView2 Runtime.

## Request scripts

Open **Script** and select **Send** to run the JavaScript before the HTTP request.
The script can edit the outgoing method, URL, headers, query parameters, and
raw or JSON body. Use `request.setHeader(name, value)` to set a header, or
edit `request.headers` and `request.params` as arrays of `[name, value]` pairs.
The `variables` object contains the effective collection and environment
variables. Changes apply to the current send.

```js
request.setHeader('Accept', 'application/json');

afterResponse((response) => {
  console.log(response.status);
  console.log(response.json());
});
```

`afterResponse` receives the HTTP status, header pairs, response body text, and
whether the body was truncated. Use `response.json()` for a JSON response.
Logs appear under **Script output**. An error before sending stops the request.
An error in an after-response callback is logged alongside the received response.

## cURL

Use the **cURL** menu in the workspace tab bar. **Import cURL** opens a request
draft from a pasted Bash-style command, including browser “Copy as cURL”
commands. **Copy as cURL** puts the active request on the clipboard in Bash
syntax, with environment variables and inherited auth already resolved. Script
hooks run when you select **Send** in Req Vex.

The importer supports HTTP methods, headers, query parameters, Basic auth,
cookies, and text, JSON, URL-encoded, or multipart bodies. It parses one command
as text. Shell substitutions, file-backed raw bodies, and unsupported flags
such as redirect or TLS overrides are reported in the import dialog.

## Traffic capture

Req Vex starts capturing local HTTP requests on launch. Open **Traffic** to see the capture status and requests. Approve the operating system's capture permission when prompted. To inspect HTTPS, open **Open HTTPS certificate** and trust the public certificate for the account or application being tested. The private CA key stays in the user's Req Vex data directory. Apps with certificate pinning may reject interception.

Select a request to inspect its request and response headers and body previews. Capture continues while you use other workspace views. Use **Stop capture** to end the session and **Start capture** to start it again. The table keeps the latest 1,000 requests in memory and previews up to 8 KiB per body.

Desktop builds use Python 3 on the build machine to stage a checksum-pinned mitmproxy distribution. End users receive the engine with the application. On Windows x64, build the Flutter release, then run `windows/package.ps1 -WixDirectory <path-to-WiX-3-bin>` to create `build/installer/Req-Vex-x64.msi`.
