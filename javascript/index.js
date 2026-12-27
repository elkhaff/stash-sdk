'use strict';

/**
 * stashcc — SDK resmi stash.cc.cd.
 * [ID] Klien kecil tanpa dependency untuk upload/download file anonim dengan
 * tautan kedaluwarsa, enkripsi client-side, album, dan pengelolaan file.
 * [EN] Tiny zero-dependency client for anonymous file upload/download with
 * expiring links, client-side encryption, albums, and file management.
 *
 * @example
 * const stash = require('stashcc');
 * const res = await stash.upload(new File(['halo'], 'halo.txt'), { expiry: '1d' });
 * console.log(res.url, res.delete_token);
 */

const { BASE_URL } = require('./lib/constants');
const { encryptFile, decryptBuffer } = require('./lib/crypto');
const { upload } = require('./lib/upload');
const { download } = require('./lib/download');
const { remove, extend, album, report, health } = require('./lib/manage');

module.exports = {
	upload,
	download,
	remove,
	extend,
	album,
	report,
	health,
	encryptFile,
	decryptBuffer,
	BASE_URL
};
