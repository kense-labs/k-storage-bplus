namespace bplus_sha;

import std;

let SHA256_K: u32[64] = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
];

struct Sha256 {
    h: u32[8] = [
        0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
        0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
    ],
    buf:         u8[64] = [0; 64],
    buf_len:     i64    = 0,
    total_bytes: u64    = 0,
}

inline fn sha256_init() -> Sha256 {
    return Sha256 { .. };
}

inline fn sha256_step(a: u32, b: u32, c: u32, d: u32&, e: u32, f: u32, g: u32, h: u32&, kw: u32) {
    let s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
    let ch = g ^ (e & (f ^ g));
    let t1 = h + s1 + ch + kw;
    let s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
    let maj = (a & b) | (c & (a | b));
    d = d + t1;
    h = t1 + s0 + maj;
}

inline fn sha256_block(st: Sha256&, blk: const u8[:]) {
    let b64 = blk[..64];
    var w: u32[64] = [0; 64];
    for i in 16 {
        let j = i * 4;
        w[i] = ((b64[j] as u32) << 24) | ((b64[j + 1] as u32) << 16) |
               ((b64[j + 2] as u32) << 8) | b64[j + 3];
    }
    for i in 16..64 {
        let s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        let s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    var a = st.h[0];
    var b = st.h[1];
    var c = st.h[2];
    var d = st.h[3];
    var e = st.h[4];
    var f = st.h[5];
    var g = st.h[6];
    var h = st.h[7];
    for r in 8 {
        let i = r * 8;
        sha256_step(a, b, c, d, e, f, g, h, SHA256_K[i] + w[i]);
        sha256_step(h, a, b, c, d, e, f, g, SHA256_K[i + 1] + w[i + 1]);
        sha256_step(g, h, a, b, c, d, e, f, SHA256_K[i + 2] + w[i + 2]);
        sha256_step(f, g, h, a, b, c, d, e, SHA256_K[i + 3] + w[i + 3]);
        sha256_step(e, f, g, h, a, b, c, d, SHA256_K[i + 4] + w[i + 4]);
        sha256_step(d, e, f, g, h, a, b, c, SHA256_K[i + 5] + w[i + 5]);
        sha256_step(c, d, e, f, g, h, a, b, SHA256_K[i + 6] + w[i + 6]);
        sha256_step(b, c, d, e, f, g, h, a, SHA256_K[i + 7] + w[i + 7]);
    }
    st.h[0] = st.h[0] + a;
    st.h[1] = st.h[1] + b;
    st.h[2] = st.h[2] + c;
    st.h[3] = st.h[3] + d;
    st.h[4] = st.h[4] + e;
    st.h[5] = st.h[5] + f;
    st.h[6] = st.h[6] + g;
    st.h[7] = st.h[7] + h;
}

inline fn sha256_update(st: Sha256&, data: const u8[:]) {
    var pos: i64 = 0;
    st.total_bytes = st.total_bytes + (data.len as u64);
    while pos + 64 <= data.len {
        sha256_block(st, data[pos..pos + 64]);
        pos += 64;
    }
    var bl = st.buf_len;
    while pos < data.len {
        st.buf[bl & 63] = data[pos];
        bl += 1;
        pos += 1;
    }
    st.buf_len = bl;
}

inline fn sha256_final(st: Sha256&) -> u8[32] {
    let bits = st.total_bytes * 8;
    var bl = st.buf_len;
    st.buf[bl & 63] = 0x80;
    bl += 1;
    if bl > 56 {
        while bl < 64 {
            st.buf[bl & 63] = 0;
            bl += 1;
        }
        sha256_block(st, st.buf[..]);
        bl = 0;
    }
    while bl < 56 {
        st.buf[bl & 63] = 0;
        bl += 1;
    }
    st.buf_len = bl;
    for i in 8 {
        let shift = (7 - i) * 8;
        st.buf[56 + i] = ((bits >> (shift as u64)) & 0xFF) as! u8;
    }
    sha256_block(st, st.buf[..]);
    var out: u8[32] = [0; 32];
    for i in 8 {
        let v = st.h[i];
        out[i * 4] = ((v >> 24) & 0xFF) as! u8;
        out[i * 4 + 1] = ((v >> 16) & 0xFF) as! u8;
        out[i * 4 + 2] = ((v >> 8) & 0xFF) as! u8;
        out[i * 4 + 3] = (v & 0xFF) as! u8;
    }
    return out;
}

inline fn sha256(data: const u8[:]) -> u8[32] {
    var st = sha256_init();
    sha256_update(st, data);
    return sha256_final(st);
}

inline fn hex_encode(data: const u8[:], out: u8[>..]&) {
    let digits = "0123456789abcdef";
    for b in data {
        out.push(digits[(b >> 4) as i64]);
        out.push(digits[(b & 15) as i64]);
    }
}

inline fn sha256_hex(data: const u8[:]) -> u8[>..] {
    let digest = sha256(data);
    var out: u8[>..] = [];
    hex_encode(digest[..], out);
    return out;
}
