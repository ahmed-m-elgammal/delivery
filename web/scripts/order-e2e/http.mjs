// The HTTP side of the e2e: one fetch wrapper, the three shapes the app uses
// (RPC, table read, sign-in) and the error text for a failed call. Same
// publishable key and headers as the app.

import { KEY, URL } from './config.mjs';

export const errOf = (r) => (r.data && (r.data.message || r.data.error_description || r.data.msg)) || JSON.stringify(r.data).slice(0, 240);

export async function req(path, { method = 'GET', body, token, prefer } = {}) {
  const res = await fetch(`${URL}${path}`, {
    method,
    headers: {
      apikey: KEY,
      Authorization: `Bearer ${token || KEY}`,
      'Content-Type': 'application/json',
      ...(prefer ? { Prefer: prefer } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await res.text();
  let data; try { data = text ? JSON.parse(text) : null; } catch { data = text; }
  return { status: res.status, data };
}

export const rpc = (name, params, token) => req(`/rest/v1/rpc/${name}`, { method: 'POST', body: params ?? {}, token });
export const table = (name, query, token) => req(`/rest/v1/${name}?${query}`, { token });

export async function signIn(email, password) {
  const r = await req('/auth/v1/token?grant_type=password', { method: 'POST', body: { email, password } });
  const token = r.data?.access_token;
  if (!token) throw new Error(`sign-in failed for ${email}: ${r.status} ${errOf(r)}`);
  return token;
}
