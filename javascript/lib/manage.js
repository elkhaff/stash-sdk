'use strict';

/**
 * [ID] Pengelolaan file: hapus, perpanjang, album, laporan, dan status layanan.
 * [EN] File management: delete, extend, albums, reports, and service health.
 */

const { BASE_URL } = require('./constants');
const { postJson } = require('./http');

/**
 * [ID] Hapus file permanen memakai delete_token dari hasil upload.
 * [EN] Permanently delete a file using the delete_token from its upload result.
 * @param {string} id - [ID] ID file. [EN] File ID.
 * @param {string} token - [ID] delete_token pemilik. [EN] Owner delete_token.
 * @param {Object} [options] - [ID] Opsi tambahan. [EN] Extra options.
 * @param {AbortSignal} [options.signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<{ok: boolean}>} [ID] Konfirmasi penghapusan. [EN] Deletion confirmation.
 * @throws {Error} [ID] Bila token salah atau file tidak ada. [EN] If the token is wrong or the file is gone.
 * @example
 * await stash.remove(res.id, res.delete_token);
 */
function remove(id, token, { signal } = {}) {
	return postJson('/api/delete', { id, token }, signal);
}

/**
 * [ID] Perpanjang masa berlaku file memakai delete_token pemilik.
 * [EN] Extend a file's lifetime using the owner's delete_token.
 * @param {string} id - [ID] ID file. [EN] File ID.
 * @param {string} token - [ID] delete_token pemilik. [EN] Owner delete_token.
 * @param {'5m'|'1h'|'1d'|'1mo'|'forever'} expiry - [ID] Masa berlaku baru dari sekarang. [EN] New lifetime counted from now.
 * @param {Object} [options] - [ID] Opsi tambahan. [EN] Extra options.
 * @param {AbortSignal} [options.signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<{ok: boolean, expires_at: number|null}>} [ID] Waktu kedaluwarsa baru (epoch ms, null = selamanya). [EN] New expiry time (epoch ms, null = forever).
 * @throws {Error} [ID] Bila token salah atau file tidak ada. [EN] If the token is wrong or the file is gone.
 * @example
 * await stash.extend(res.id, res.delete_token, '1mo');
 */
function extend(id, token, expiry, { signal } = {}) {
	return postJson('/api/extend', { id, token, expiry }, signal);
}

/**
 * [ID] Gabungkan 2-20 file aktif jadi satu tautan album. File terenkripsi dan
 * file berbatas unduhan tidak ikut; album berlaku sampai file paling cepat kedaluwarsa.
 * [EN] Combine 2-20 active files into one album link. Encrypted and
 * download-limited files are excluded; the album lasts until the soonest expiry.
 * @param {string[]} ids - [ID] Daftar ID file. [EN] List of file IDs.
 * @param {Object} [options] - [ID] Opsi tambahan. [EN] Extra options.
 * @param {AbortSignal} [options.signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<{ok: boolean, id: string, url: string, files: number, expires_at: number|null}>}
 * @throws {Error} [ID] Bila jumlah/ID file tidak valid. [EN] If the count or file IDs are invalid.
 * @example
 * const album = await stash.album([a.id, b.id]);
 */
function album(ids, { signal } = {}) {
	return postJson('/api/album', { ids }, signal);
}

/**
 * [ID] Laporkan file bermasalah ke pengelola layanan.
 * [EN] Report a problematic file to the service operator.
 * @param {string} id - [ID] ID file. [EN] File ID.
 * @param {'spam'|'malware'|'illegal'|'privacy'|'other'} reason - [ID] Alasan laporan. [EN] Report reason.
 * @param {string} [note] - [ID] Catatan tambahan. [EN] Optional note.
 * @param {Object} [options] - [ID] Opsi tambahan. [EN] Extra options.
 * @param {AbortSignal} [options.signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<{ok: boolean}>}
 * @example
 * await stash.report(id, 'spam', 'iklan judi');
 */
function report(id, reason, note = '', { signal } = {}) {
	return postJson('/api/report', { id, reason, note }, signal);
}

/**
 * [ID] Cek status layanan stash.cc.cd.
 * [EN] Check the stash.cc.cd service status.
 * @param {Object} [options] - [ID] Opsi tambahan. [EN] Extra options.
 * @param {AbortSignal} [options.signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<{ok: boolean, checked_at: string}>} [ID] ok=true bila layanan sehat. [EN] ok=true when the service is healthy.
 * @throws {Error} [ID] Bila endpoint status gagal. [EN] If the status endpoint fails.
 * @example
 * const { ok } = await stash.health();
 */
async function health({ signal } = {}) {
	const res = await fetch(`${BASE_URL}/api/health`, { signal });
	if (!res.ok) throw new Error(`stash health failed: ${res.status}`);
	return res.json();
}

module.exports = { remove, extend, album, report, health };
