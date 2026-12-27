'use strict';

/**
 * [ID] Lapisan HTTP SDK: fetch dengan retry backoff untuk kegagalan sementara.
 * [EN] SDK HTTP layer: fetch with backoff retries for transient failures.
 */

const { BASE_URL, MAX_RETRIES } = require('./constants');

/**
 * [ID] Jeda sebelum retry, naik eksponensial plus jitter, maksimum ~4 detik.
 * [EN] Delay before a retry, exponential with jitter, capped around 4 seconds.
 * @param {number} attempt - [ID] Nomor percobaan (mulai 1). [EN] Attempt number (starting at 1).
 * @returns {number} [ID] Jeda dalam milidetik. [EN] Delay in milliseconds.
 */
function backoffDelay(attempt) {
	return Math.min(4000, 300 * 2 ** (attempt - 1)) + Math.random() * 200;
}
/**
 * [ID] Tunggu sejumlah milidetik.
 * [EN] Wait for a number of milliseconds.
 * @param {number} ms - [ID] Lama tunggu. [EN] How long to wait.
 * @returns {Promise<void>}
 */
function sleep(ms) {
	return new Promise((r) => setTimeout(r, ms));
}
/**
 * [ID] ID acak 22 karakter untuk sesi upload chunked.
 * [EN] Random 22-character ID for a chunked upload session.
 * @returns {string}
 */
function randomId() {
	return crypto.randomUUID().replaceAll('-', '').slice(0, 22);
}

/**
 * [ID] Kirim request dan parse JSON, dengan retry otomatis untuk error
 * jaringan, 429, dan 5xx (kecuali 507). Header Retry-After dihormati.
 * [EN] Send a request and parse JSON, retrying automatically on network
 * errors, 429, and 5xx (except 507). The Retry-After header is honored.
 * @param {string} url - [ID] URL tujuan. [EN] Target URL.
 * @param {() => RequestInit} makeInit - [ID] Pembuat opsi fetch, dipanggil ulang tiap percobaan agar body segar. [EN] Fetch options factory, called again per attempt so the body is fresh.
 * @param {AbortSignal} [signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<any>} [ID] Body JSON respons. [EN] JSON response body.
 * @throws {Error} [ID] Error server dengan properti `status`, atau error jaringan/abort. [EN] Server error with a `status` property, or a network/abort error.
 */
async function send(url, makeInit, signal) {
	let attempt = 0;
	for (;;) {
		attempt++;
		let res;
		try {
			res = await fetch(url, { ...makeInit(), signal });
		} catch (e) {
			if (signal?.aborted || attempt >= MAX_RETRIES) throw e;
			await sleep(backoffDelay(attempt));
			continue;
		}
		if (res.ok) return res.json();

		const retriable = res.status === 429 || (res.status >= 500 && res.status !== 507);
		if (retriable && attempt < MAX_RETRIES) {
			const wait = Number(res.headers.get('retry-after')) * 1000;
			await sleep(wait > 0 ? Math.min(wait, 15000) : backoffDelay(attempt));
			continue;
		}
		const body = await res.json().catch(() => null);
		const err = new Error(body?.message || `stash request failed: ${res.status}`);
		err.status = res.status;
		throw err;
	}
}

/**
 * [ID] POST JSON ke endpoint stash.cc.cd.
 * [EN] POST JSON to a stash.cc.cd endpoint.
 * @param {string} path - [ID] Path endpoint, mis. `/api/delete`. [EN] Endpoint path, e.g. `/api/delete`.
 * @param {Object} payload - [ID] Body yang di-JSON-kan. [EN] Body to JSON-encode.
 * @param {AbortSignal} [signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<any>} [ID] Body JSON respons. [EN] JSON response body.
 * @throws {Error} [ID] Bila server menolak atau jaringan gagal. [EN] If the server rejects or the network fails.
 */
function postJson(path, payload, signal) {
	return send(
		`${BASE_URL}${path}`,
		() => ({
			method: 'POST',
			headers: { 'content-type': 'application/json' },
			body: JSON.stringify(payload)
		}),
		signal
	);
}

module.exports = { send, postJson, randomId };
