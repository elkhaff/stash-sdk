'use strict';

/**
 * [ID] Konstanta bersama SDK: alamat layanan dan parameter upload chunked.
 * [EN] Shared SDK constants: service address and chunked-upload parameters.
 */

/** [ID] Alamat dasar layanan stash.cc.cd. [EN] Base URL of the stash.cc.cd service. @type {string} */
const BASE_URL = 'https://stash.cc.cd';

/** [ID] Di bawah ukuran ini file dikirim sekali jalan (4 MiB). [EN] Files below this size are sent in one request (4 MiB). @type {number} */
const SINGLE_SHOT_THRESHOLD = 4 * 1024 * 1024;
/** [ID] Ukuran tiap chunk upload besar (2 MiB). [EN] Size of each chunk for large uploads (2 MiB). @type {number} */
const CHUNK_SIZE = 2 * 1024 * 1024;
/** [ID] Jumlah chunk yang dikirim bersamaan. [EN] Number of chunks sent in parallel. @type {number} */
const CHUNK_CONCURRENCY = 6;
/** [ID] Batas percobaan ulang request yang gagal sementara. [EN] Maximum retries for transient request failures. @type {number} */
const MAX_RETRIES = 5;

module.exports = {
	BASE_URL,
	SINGLE_SHOT_THRESHOLD,
	CHUNK_SIZE,
	CHUNK_CONCURRENCY,
	MAX_RETRIES
};
