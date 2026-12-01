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
