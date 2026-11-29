import { mkdir, readFile, writeFile } from "node:fs/promises";

const sourceUrl = new URL("./index.html", import.meta.url);
const iconUrl = new URL("./favicon.png", import.meta.url);
const screenshotUrl = new URL("./screenshot.png", import.meta.url);
const ogImageUrl = new URL("./og-image.png", import.meta.url);
const [sourceHtml, icon, screenshot, ogImage] = await Promise.all([
  readFile(sourceUrl, "utf8"),
  readFile(iconUrl),
  readFile(screenshotUrl),
  readFile(ogImageUrl)
]);
const html = sourceHtml.replaceAll(
  /(href|src)="favicon\.png"/g,
  `$1="data:image/png;base64,${icon.toString("base64")}"`
).replace(
  'src="screenshot.png"',
  `src="data:image/png;base64,${screenshot.toString("base64")}"`
);
const ogImageBase64 = ogImage.toString("base64");
const worker = `const page = ${JSON.stringify(html)};
const ogImage = Uint8Array.from(atob(${JSON.stringify(ogImageBase64)}), (char) => char.charCodeAt(0));

export default {
  fetch(request) {
    const url = new URL(request.url);
    if (url.pathname === "/og-image.png") {
      return new Response(ogImage, {
        headers: {
          "content-type": "image/png",
          "cache-control": "public, max-age=86400"
        }
      });
    }
    return new Response(page, {
      headers: {
        "content-type": "text/html; charset=utf-8",
        "cache-control": "public, max-age=300"
      }
    });
  }
};
`;

await mkdir(new URL("./dist/server/", import.meta.url), { recursive: true });
await writeFile(new URL("./dist/server/index.js", import.meta.url), worker);
