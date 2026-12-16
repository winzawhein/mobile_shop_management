// The runner reads the committed public brand directly. Never forward the
// dashboard request, caller credentials or customer data to GitHub.
export async function requestBrandCheck(token: string | undefined, send = fetch) {
  if (!token?.trim()) return "unconfigured";
  const endpoint = "https://api.github.com/repos/winzawhein/mobile_shop_management/actions/workflows/android-release.yml/dispatches";
  try {
    const response = await send(endpoint, {
      method: "POST",
      redirect: "error",
      signal: AbortSignal.timeout(5000),
      headers: {
        "Authorization": "Bearer " + token.trim(),
        "Accept": "application/vnd.github+json",
        "Content-Type": "application/json",
        "User-Agent": "fast-fix-shop-admin",
      },
      body: JSON.stringify({ ref: "main", inputs: { force: false } }),
    });
    if (response.ok) return "queued";
    console.warn("Brand check rejected", response.status);
  } catch {
    console.warn("Brand check unavailable");
  }
  return "pending";
}
