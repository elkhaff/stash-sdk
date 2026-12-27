'use strict';

/**
 * [ID] Unduhan file, termasuk dekripsi otomatis untuk file berpassword.
 * [EN] File downloads, including automatic decryption for password files.
 */

const { BASE_URL } = require('./constants');
const { decryptBuffer } = require('./crypto');

/**
 * [ID] Ambil nama file dari header Content-Disposition.
 * [EN] Extract the filename from the Content-Disposition header.
 * @param {Response} res - [ID] Respons fetch. [EN] Fetch response.
 * @param {string} fallback - [ID] Nama cadangan bila header tidak ada. [EN] Fallback name when the header is absent.
 * @returns {string} [ID] Nama file. [EN] Filename.
 */
function parseFilename(res, fallback) {
	const cd = res.headers.get('content-disposition') || '';
	const m = cd.match(/filename\*=UTF-8''([^;]+)/i) || cd.match(/filename="?([^";]+)"?/i);
	if (!m) return fallback;
	try {
		return decodeURIComponent(m[1]);
	} catch {
		return m[1];
	}
}

/**
 * [ID] Ambil file dari stash.cc.cd. Kalau file terenkripsi, beri `password`
 * supaya otomatis didekripsi, persis proses buka-password di halaman preview.
 * Tanpa password, file biasa dikembalikan apa adanya.
 * [EN] Fetch a file from stash.cc.cd. For encrypted files, pass `password`
 * to decrypt automatically, exactly like unlocking on the preview page.
 * Without a password, plain files are returned as-is.
 * @param {string} id - [ID] ID file dari tautan. [EN] File ID from the link.
 * @param {Object} [options] - [ID] Opsi unduhan. [EN] Download options.
 * @param {string} [options.password] - [ID] Password file terenkripsi. [EN] Encrypted file password.
 * @param {AbortSignal} [options.signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<{blob: Blob, name: string, mime: string}>} [ID] Isi, nama, dan MIME file. [EN] File contents, name, and MIME type.
 * @throws {Error} [ID] Bila file tidak ada/kedaluwarsa atau password salah. [EN] If the file is missing/expired or the password is wrong.
 * @example
 * const { blob, name } = await stash.download('aB3xY9kLmZ', { password: 'rahasia' });
 */
async function download(id, options = {}) {
	const { password, signal } = options;
	const res = await fetch(`${BASE_URL}/f/${id}?raw=1`, { signal });
	if (!res.ok) throw new Error(`stash download failed: ${res.status}`);

	const name = parseFilename(res, id);
	const mime =
		res.headers.get('x-stash-mime') ||
		res.headers.get('content-type') ||
		'application/octet-stream';
	const buf = await res.arrayBuffer();

	if (!password) return { blob: new Blob([buf], { type: mime }), name, mime };

	let plain;
	try {
		plain = await decryptBuffer(buf, password);
	} catch {
		throw new Error('password salah, atau file bukan file terenkripsi');
	}
	// mime asli file (video/pdf/dll) sudah tersimpan di Content-Type meski isinya ciphertext
	return { blob: new Blob([plain], { type: mime }), name: name.replace(/\.enc$/, ''), mime };
}

module.exports = { download };
