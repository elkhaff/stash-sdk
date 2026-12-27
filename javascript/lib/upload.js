'use strict';

/**
 * [ID] Upload file: sekali jalan untuk file kecil, chunked paralel untuk file
 * besar, dedup SHA-256, dan enkripsi client-side bila password diisi.
 * [EN] File uploads: single-shot for small files, parallel chunks for large
 * ones, SHA-256 dedup, and client-side encryption when a password is set.
 *
 * @typedef {Object} UploadResult
 * @property {string} id - [ID] ID file. [EN] File ID.
 * @property {string} url - [ID] Tautan pendek file. [EN] Short file link.
 * @property {string} dl - [ID] Tautan unduh langsung. [EN] Direct download link.
 * @property {string} preview - [ID] Tautan halaman preview. [EN] Preview page link.
 * @property {string} qr - [ID] Tautan gambar QR. [EN] QR image link.
 * @property {string} name - [ID] Nama file. [EN] Filename.
 * @property {number} size - [ID] Ukuran byte. [EN] Size in bytes.
 * @property {string} mime - [ID] Tipe MIME. [EN] MIME type.
 * @property {string} sha - [ID] SHA-256 hex isi tersimpan. [EN] SHA-256 hex of stored contents.
 * @property {boolean} encrypted - [ID] True bila terenkripsi password. [EN] True when password-encrypted.
 * @property {boolean} has_thumb - [ID] True bila thumbnail tersedia. [EN] True when a thumbnail exists.
 * @property {number} uploaded_at - [ID] Waktu upload (epoch ms). [EN] Upload time (epoch ms).
 * @property {number|null} expires_at - [ID] Waktu kedaluwarsa (epoch ms, null = selamanya). [EN] Expiry time (epoch ms, null = forever).
 * @property {boolean} dedup - [ID] True bila isi sama sudah ada. [EN] True when identical contents already existed.
 * @property {string} delete_token - [ID] Token pemilik untuk hapus/perpanjang, hanya muncul sekali, simpan baik-baik. [EN] Owner token for delete/extend, shown only once, keep it safe.
 * @property {number|null} max_downloads - [ID] Batas unduhan bila diatur. [EN] Download limit when set.
 */

const { BASE_URL, SINGLE_SHOT_THRESHOLD, CHUNK_SIZE, CHUNK_CONCURRENCY } = require('./constants');
const { encryptFile, sha256Hex } = require('./crypto');
const { send, randomId } = require('./http');

/**
 * [ID] Upload sekali jalan untuk file di bawah ambang chunked.
 * [EN] Single-shot upload for files below the chunked threshold.
 * @param {File|Blob} file - [ID] File yang dikirim (sudah terenkripsi bila berpassword). [EN] File to send (already encrypted when a password is set).
 * @param {Object} opts - [ID] Parameter upload. [EN] Upload parameters.
 * @param {string} opts.expiry - [ID] Masa berlaku. [EN] Lifetime.
 * @param {string} opts.sha - [ID] SHA-256 isi terkirim. [EN] SHA-256 of the sent contents.
 * @param {boolean} opts.encrypted - [ID] Penanda enkripsi. [EN] Encryption flag.
 * @param {string|null} opts.origMime - [ID] MIME asli file terenkripsi. [EN] Original MIME of an encrypted file.
 * @param {string|null} opts.origName - [ID] Nama asli file terenkripsi. [EN] Original name of an encrypted file.
 * @param {number|null} opts.maxDownloads - [ID] Batas unduhan. [EN] Download limit.
 * @param {AbortSignal} [opts.signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<UploadResult>}
 */
function uploadSingle(file, { expiry, sha, encrypted, origMime, origName, maxDownloads, signal }) {
	return send(
		`${BASE_URL}/api/upload`,
		() => {
			const form = new FormData();
			form.append('file', file, file.name || 'file');
			form.append('expiry', expiry);
			form.append('sha', sha);
			if (maxDownloads) form.append('maxDownloads', String(maxDownloads));
			if (encrypted) {
				form.append('encrypted', '1');
				if (origMime) form.append('origMime', origMime);
				if (origName) form.append('origName', origName);
			}
			return { method: 'POST', body: form };
		},
		signal
	);
}

/**
 * [ID] Kirim satu chunk; chunk pertama sekalian membawa sha/expiry untuk dedup.
 * [EN] Send one chunk; the first chunk also carries sha/expiry for dedup.
 * @param {string} uploadId - [ID] ID sesi upload. [EN] Upload session ID.
 * @param {number} index - [ID] Nomor chunk (mulai 0). [EN] Chunk index (starting at 0).
 * @param {number} total - [ID] Total chunk. [EN] Total chunks.
 * @param {Blob} blob - [ID] Potongan file. [EN] File slice.
 * @param {string|null} sha - [ID] SHA-256 untuk dedup (chunk pertama). [EN] SHA-256 for dedup (first chunk).
 * @param {string} expiry - [ID] Masa berlaku. [EN] Lifetime.
 * @param {number|null} maxDownloads - [ID] Batas unduhan. [EN] Download limit.
 * @param {AbortSignal} [signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<Object>} [ID] Respons server, bisa berisi dedup hit. [EN] Server response, may contain a dedup hit.
 */
function uploadChunk(uploadId, index, total, blob, sha, expiry, maxDownloads, signal) {
	return send(
		`${BASE_URL}/api/upload/chunk`,
		() => {
			const form = new FormData();
			form.append('uploadId', uploadId);
			form.append('index', String(index));
			form.append('total', String(total));
			form.append('chunk', blob, `part-${index}`);
			if (index === 0 && sha) {
				form.append('sha', sha);
				form.append('expiry', expiry);
				if (maxDownloads) form.append('maxDownloads', String(maxDownloads));
			}
			return { method: 'POST', body: form };
		},
		signal
	);
}

/**
 * [ID] Upload file besar per chunk secara paralel, lalu finalisasi di server.
 * [EN] Upload a large file in parallel chunks, then finalize on the server.
 * @param {File|Blob} file - [ID] File yang dikirim. [EN] File to send.
 * @param {Object} opts - [ID] Parameter upload. [EN] Upload parameters.
 * @param {string} opts.expiry - [ID] Masa berlaku. [EN] Lifetime.
 * @param {string|null} opts.dedupSha - [ID] SHA-256 asli untuk dedup (null bila terenkripsi). [EN] Original SHA-256 for dedup (null when encrypted).
 * @param {string} opts.integritySha - [ID] SHA-256 isi terkirim. [EN] SHA-256 of the sent contents.
 * @param {boolean} opts.encrypted - [ID] Penanda enkripsi. [EN] Encryption flag.
 * @param {string|null} opts.origMime - [ID] MIME asli. [EN] Original MIME.
 * @param {string|null} opts.origName - [ID] Nama asli. [EN] Original name.
 * @param {number|null} opts.maxDownloads - [ID] Batas unduhan. [EN] Download limit.
 * @param {(percent: number) => void} [opts.onProgress] - [ID] Callback progres 0-100. [EN] Progress callback 0-100.
 * @param {AbortSignal} [opts.signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<UploadResult>}
 */
async function uploadChunked(
	file,
	{ expiry, dedupSha, integritySha, encrypted, origMime, origName, maxDownloads, onProgress, signal }
) {
	const uploadId = randomId();
	const total = Math.ceil(file.size / CHUNK_SIZE);
	let done = 0;
	let dedupHit = null;
	let next = 0;
	let stop = false;

	await Promise.all(
		Array.from({ length: Math.min(CHUNK_CONCURRENCY, total) }, async () => {
			while (!stop) {
				if (signal?.aborted) {
					stop = true;
					return;
				}
				const i = next++;
				if (i >= total) return;
				const blob = file.slice(i * CHUNK_SIZE, Math.min((i + 1) * CHUNK_SIZE, file.size));
				const res = await uploadChunk(uploadId, i, total, blob, i === 0 ? dedupSha : null, expiry, maxDownloads, signal);
				if (res?.dedup) {
					stop = true;
					dedupHit = res;
					return;
				}
				done++;
				onProgress?.(Math.min(96, Math.round((done / total) * 96)));
			}
		})
	);

	if (dedupHit) {
		onProgress?.(100);
		return dedupHit;
	}

	const data = await send(
		`${BASE_URL}/api/upload/finish`,
		() => ({
			method: 'POST',
			headers: { 'content-type': 'application/json' },
			body: JSON.stringify({
				uploadId,
				total,
				name: file.name || 'file',
				mime: file.type || 'application/octet-stream',
				size: file.size,
				sha: integritySha,
				expiry,
				maxDownloads,
				encrypted,
				origMime,
				origName
			})
		}),
		signal
	);
	onProgress?.(100);
	return data;
}

/**
 * [ID] Upload file ke stash.cc.cd tanpa akun. Otomatis memilih sekali jalan
 * atau chunked sesuai ukuran, dedup isi yang sama, dan mengenkripsi di sisi
 * klien bila password diisi (password tidak pernah dikirim ke server).
 * [EN] Upload a file to stash.cc.cd with no account. Automatically picks
 * single-shot or chunked by size, dedups identical contents, and encrypts
 * client-side when a password is set (it never reaches the server).
 * @param {File|Blob} file - [ID] File yang diupload, maksimum 50 MB. [EN] File to upload, maximum 50 MB.
 * @param {Object} [options] - [ID] Opsi upload. [EN] Upload options.
 * @param {'5m'|'1h'|'1d'|'1mo'|'forever'} [options.expiry='1d'] - [ID] Masa berlaku tautan. [EN] Link lifetime.
 * @param {string} [options.password] - [ID] Bila diisi, file dienkripsi sebelum diupload. [EN] When set, the file is encrypted before uploading.
 * @param {number|null} [options.maxDownloads] - [ID] Batas jumlah unduhan (1, 3, atau 10). [EN] Download count limit (1, 3, or 10).
 * @param {(percent: number) => void} [options.onProgress] - [ID] Callback progres upload chunked. [EN] Chunked upload progress callback.
 * @param {AbortSignal} [options.signal] - [ID] Sinyal pembatalan. [EN] Cancellation signal.
 * @returns {Promise<UploadResult>} [ID] Tautan file dan delete_token pemilik. [EN] File links and the owner delete_token.
 * @throws {Error} [ID] Bila file terlalu besar, kuota habis, atau jaringan gagal. [EN] If the file is too large, quota is exhausted, or the network fails.
 * @example
 * const res = await stash.upload(file, { expiry: '1h', maxDownloads: 3 });
 * console.log(res.url);
 */
async function upload(file, options = {}) {
	const { expiry = '1d', password, maxDownloads = null, onProgress, signal } = options;

	let fileToSend = file;
	let origMime = null;
	let origName = null;
	if (password) {
		origMime = file.type || 'application/octet-stream';
		origName = file.name || 'file';
		fileToSend = await encryptFile(file, password);
	}

	const dedupSha = password ? null : await sha256Hex(file);
	const integritySha = password ? await sha256Hex(fileToSend) : dedupSha;

	if (fileToSend.size < SINGLE_SHOT_THRESHOLD) {
		return uploadSingle(fileToSend, {
			expiry,
			sha: integritySha,
			encrypted: !!password,
			origMime,
			origName,
			maxDownloads,
			signal
		});
	}

	return uploadChunked(fileToSend, {
		expiry,
		dedupSha,
		integritySha,
		encrypted: !!password,
		origMime,
		origName,
		maxDownloads,
		onProgress,
		signal
	});
}

module.exports = { upload };
