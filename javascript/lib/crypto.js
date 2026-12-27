'use strict';

/**
 * [ID] Enkripsi client-side AES-GCM-256 dengan kunci PBKDF2-SHA256.
 * Format sama persis dengan web, jadi file bisa dibuka di halaman preview.
 * [EN] Client-side AES-GCM-256 encryption with a PBKDF2-SHA256 derived key.
 * The format matches the website, so files open on the preview page.
 */

const SALT_LEN = 16;
const IV_LEN = 12;
const PBKDF2_ITER = 600_000;
const PBKDF2_ITER_LEGACY = 200_000;
const ENC_MIME = 'application/octet-stream';

/**
 * [ID] Turunkan kunci AES-GCM 256-bit dari password memakai PBKDF2-SHA256.
 * [EN] Derive a 256-bit AES-GCM key from a password using PBKDF2-SHA256.
 * @param {string} password - [ID] Password pengguna. [EN] User password.
 * @param {Uint8Array} salt - [ID] Salt acak 16 byte. [EN] Random 16-byte salt.
 * @param {number} [iterations] - [ID] Iterasi PBKDF2 (default 600.000). [EN] PBKDF2 iterations (default 600,000).
 * @returns {Promise<CryptoKey>} [ID] Kunci siap pakai encrypt/decrypt. [EN] Key ready for encrypt/decrypt.
 */
async function deriveKey(password, salt, iterations = PBKDF2_ITER) {
	const base = await crypto.subtle.importKey(
		'raw',
		new TextEncoder().encode(password),
		'PBKDF2',
		false,
		['deriveKey']
	);
	return crypto.subtle.deriveKey(
		{ name: 'PBKDF2', salt, iterations, hash: 'SHA-256' },
		base,
		{ name: 'AES-GCM', length: 256 },
		false,
		['encrypt', 'decrypt']
	);
}

/**
 * [ID] Enkripsi file sebelum diupload. Format hasil: [salt 16B][iv 12B][ciphertext],
 * sama persis dengan enkripsi di web, jadi bisa dibuka di halaman preview.
 * [EN] Encrypt a file before uploading. Output format: [salt 16B][iv 12B][ciphertext],
 * identical to the website, so it opens on the preview page.
 * @param {File|Blob} file - [ID] File asli. [EN] Original file.
 * @param {string} password - [ID] Password enkripsi, tidak pernah dikirim ke server. [EN] Encryption password, never sent to the server.
 * @returns {Promise<File>} [ID] File terenkripsi bernama `<nama>.enc`. [EN] Encrypted file named `<name>.enc`.
 * @example
 * const enc = await encryptFile(file, 'rahasia');
 */
async function encryptFile(file, password) {
	const salt = crypto.getRandomValues(new Uint8Array(SALT_LEN));
	const iv = crypto.getRandomValues(new Uint8Array(IV_LEN));
	const key = await deriveKey(password, salt);
	const ct = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, await file.arrayBuffer());
	const out = new Uint8Array(SALT_LEN + IV_LEN + ct.byteLength);
	out.set(salt, 0);
	out.set(iv, SALT_LEN);
	out.set(new Uint8Array(ct), SALT_LEN + IV_LEN);
	const name = file.name ? file.name + '.enc' : 'file.enc';
	return new File([out], name, { type: ENC_MIME });
}

/**
 * [ID] Dekripsi buffer hasil encryptFile. Otomatis mencoba iterasi lama
 * (200.000) bila iterasi sekarang (600.000) gagal, jadi file lama tetap terbuka.
 * [EN] Decrypt a buffer produced by encryptFile. Falls back to the legacy
 * iteration count (200,000) when the current one (600,000) fails.
 * @param {ArrayBuffer|Uint8Array} buf - [ID] Isi file terenkripsi. [EN] Encrypted file contents.
 * @param {string} password - [ID] Password saat enkripsi. [EN] Password used at encryption time.
 * @returns {Promise<ArrayBuffer>} [ID] Isi file asli. [EN] Original file contents.
 * @throws {Error} [ID] Bila password salah atau data rusak. [EN] If the password is wrong or data is corrupt.
 * @example
 * const plain = await decryptBuffer(await res.arrayBuffer(), 'rahasia');
 */
async function decryptBuffer(buf, password) {
	const bytes = new Uint8Array(buf);
	const salt = bytes.slice(0, SALT_LEN);
	const iv = bytes.slice(SALT_LEN, SALT_LEN + IV_LEN);
	const ct = bytes.slice(SALT_LEN + IV_LEN);
	try {
		const key = await deriveKey(password, salt);
		return await crypto.subtle.decrypt({ name: 'AES-GCM', iv }, key, ct);
	} catch {
		const key = await deriveKey(password, salt, PBKDF2_ITER_LEGACY);
		return crypto.subtle.decrypt({ name: 'AES-GCM', iv }, key, ct);
	}
}

/**
 * [ID] Hitung SHA-256 file sebagai hex, dipakai untuk dedup dan integritas.
 * [EN] Compute the file SHA-256 as hex, used for dedup and integrity.
 * @param {File|Blob} file - [ID] File yang dihitung. [EN] File to hash.
 * @returns {Promise<string>} [ID] Digest hex 64 karakter. [EN] 64-character hex digest.
 */
async function sha256Hex(file) {
	const buf = await crypto.subtle.digest('SHA-256', await file.arrayBuffer());
	return Array.from(new Uint8Array(buf))
		.map((b) => b.toString(16).padStart(2, '0'))
		.join('');
}

module.exports = { encryptFile, decryptBuffer, sha256Hex };
