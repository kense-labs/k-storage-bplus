import std;
import storage_bplus from "..";
import os;
fn main() {
    var dir = str(""); assert(temp_dir(dir)); let path = str(dir, "/bplus-", random_seed());
    var big = str(""); for i in 9000 { big.push((i % 251) as u8); }
    let names = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l"]; var rows: storage_bplus::Entry[>..] = [];
    for i in names.len { rows.push(storage_bplus::Entry { names[i], if i == 3 { big[..] } else { names[i] } }); }
    assert(storage_bplus::save(path, rows, 4) == 0); defer delete_file(path); var raw = str(""); assert(read_file(path, raw));
    check_image(raw, rows);
    for i in rows.len { var value = str(""); assert(storage_bplus::find_value(raw, names[i], value) == 0 && value[..] == rows[i].value); }
    var buf = str("keep"); assert(storage_bplus::find_value(raw, "z", buf) == 5 && buf == "keep");
    let old = str(raw); raw[21000] ^= 1; assert(storage_bplus::find_value(raw, "a", buf) == 4 && buf == "keep");
    for i in 16 { let n = (random_seed() % (old.len as u64)) as i64; assert(write_file_atomic(path, old[..n])); var cut = str(""); assert(read_file(path, cut) && storage_bplus::find_value(cut, "d", buf) == 4 && buf == "keep"); }
    assert(write_file_atomic(path, old)); rows[1].key = "a"; assert(storage_bplus::save(path, rows, 4) == 3);
    var replay = str(""); assert(read_file(path, replay) && replay == old && storage_bplus::find_value(replay, "d", buf) == 0 && buf[4..] == big[..]);
    recover_file(path);
    padded(path);
    // Branch-to-branch image for find_value depth check.
    var b2b = str(old[..old.len - 32]);
    b2b[5 * 4096 + 8] = 1;
    let b2b_hash = storage_bplus::snapshot_digest(b2b);
    b2b.append(b2b_hash);
    assert(storage_bplus::find_value(b2b, "a", buf) == 4);
    // Direct unsigned_field 9-byte overflow & unpack_revision incomplete record check.
    var upos = 0;
    assert(storage_bplus::unsigned_field("\x80\x80\x80\x80\x80\x80\x80\x80\x80", upos, 9) == -1);
    var bad_live = storage_bplus::Live { .. };
    let bad_rev_data = "\0\0\0\0\0\0\0\x02_\0\0\0\0\0\0\0\0\x0a\x01a";
    assert(!storage_bplus::unpack_revision(bad_rev_data, storage_bplus::Record { 0, 17, bad_rev_data.len, false }, bad_live));
    // Sealed recover_etcd image with freelist entry (page 6) and meta.storageVersion.
    var sdb = str("");
    for i in 2 { storage_bplus::allocate(sdb, i, 4, 0, 4096); storage_bplus::meta(sdb[i * 4096..], i, 7); }
    storage_bplus::allocate(sdb, 2, 16, 1, 4096);
    storage_bplus::put(sdb, 2 * 4096 + 16, 8, 6);
    let sdirs = [storage_bplus::Entry { "key", "\x04\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" },
                 storage_bplus::Entry { "meta", "\x05\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" }];
    storage_bplus::leaf(sdb, sdirs); sdb[12304] = 1; sdb[12320] = 1;
    let srows = [storage_bplus::Entry { "\0\0\0\0\0\0\0\x02_\0\0\0\0\0\0\0\0", "\x0a\x01a\x10\x02\x18\x02\x20\x01\x2a\x01x" }];
    storage_bplus::leaf(sdb, srows);
    let smeta = [storage_bplus::Entry { "storageVersion", "3.5.0" }];
    storage_bplus::leaf(sdb, smeta);
    storage_bplus::allocate(sdb, 6, 0, 0, 4096);
    let shash = storage_bplus::snapshot_digest(sdb);
    sdb.append(shash);
    var slive: storage_bplus::Live[>..] = []; var sstat = storage_bplus::Status { .. };
    assert(storage_bplus::recover_etcd(sdb, slive, sstat) == 0 && sstat.version[..] == "3.5.0" && slive.len == 1);
    assert(storage_bplus::bplus_diagnostic(4) == "invalid snapshot"); print("E2E OK");
}

fn check_image(raw: const u8[:], rows: const storage_bplus::Entry[:]) {
    var records: storage_bplus::Record[>..] = [];
    var info = storage_bplus::Image { .. };
    assert(storage_bplus::scan_bucket(raw, "key", records, info) == 0 && info.tx == 3 && info.size == 4096 && records.len == rows.len);
    for i in records.len {
        let r = records[i];
        assert(!r.bucket && raw[r.key..r.value] == rows[i].key && raw[r.value..r.end] == rows[i].value);
    }
    assert(storage_bplus::scan_bucket(raw, "other", records, info) == 5);
    var invalid = str(raw); invalid[invalid.len - 1] ^= 1;
    assert(storage_bplus::scan_bucket(invalid, "key", records, info) == 4);
    let base = 4 * 4096;
    let n = storage_bplus::get(raw, base + 10, 2);
    for i in 9 {
        var bytes = str(raw[..raw.len - 32]);
        if i == 0 { bytes[72] ^= 1; }
        if i == 1 { bytes[4096 + 72] ^= 1; }
        if i == 2 { bytes[base + 24] = 4; }
        if i == 3 { bytes[base + 40] = bytes[base + 24]; }
        if i == 4 { bytes[base + 16 + n * 16] ^= 1; }
        if i == 5 { bytes[base + 12] = 250; }
        if i == 6 { bytes[5 * 4096 + 20] ^= 1; }
        if i == 7 { bytes[base + 24] = 3; }
        if i == 8 { bytes[3 * 4096 + 35] = 2; }
        assert(storage_bplus::scan_pages(bytes, "key", records, info) == 4 && records.len == rows.len && info.tx == 3 && raw[records[0].key..records[0].value] == "a");
    }
}
fn recover_file(path: const u8[:]) {
    let records = [
        storage_bplus::Entry { "\0\0\0\0\0\0\0\x02_\0\0\0\0\0\0\0\0", "\x0a\x01z\x10\x02\x18\x02\x20\x01" },
        storage_bplus::Entry { "\0\0\0\0\0\0\0\x02_\0\0\0\0\0\0\0\x01", "\x0a\x01a\x10\x02\x18\x02\x20\x01\x2a\x03a\0b" },
        storage_bplus::Entry { "\0\0\0\0\0\0\0\x03_\0\0\0\0\0\0\0\0t", "\x0a\x01z" },
        storage_bplus::Entry { "\0\0\0\0\0\0\0\x04_\0\0\0\0\0\0\0\0", "\x0a\x01z\x10\x04\x18\x04\x20\x01" },
    ];
    assert(storage_bplus::save(path, records, 4) == 0);
    var raw = str(""); assert(read_file(path, raw));
    var rows: storage_bplus::Live[>..] = []; var info = storage_bplus::Status { .. };
    assert(storage_bplus::recover_etcd(raw, rows, info) == 0 && info.count == 2 && info.revision == 4);
    let a = rows[0]; let z = rows[1];
    assert(raw[a.key..a.stop] == "a" && raw[a.value..a.end] == "a\0b" && a.modified == 2);
    assert(raw[z.key..z.stop] == "z" && z.value == z.end && z.created == 4 && z.version == 1);
    for i in 32 {
        assert(storage_bplus::recover_etcd(raw[..raw.len - i - 1], rows, info) == 4 && rows.len == 2 && info.revision == 4);
    }
}
fn padded(path: const u8[:]) {
    var db = str("");
    for i in 2 { storage_bplus::allocate(db, i, 4, 0, 4096); storage_bplus::meta(db[i * 4096..], i, 6); }
    storage_bplus::allocate(db, 2, 16, 0, 4096);
    var inline_bkt = str("\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0");
    var il = str("");
    let irows = [storage_bplus::Entry { "k", "v" }];
    storage_bplus::leaf(il, irows);
    inline_bkt.append(il[..34]);
    let dirs = [storage_bplus::Entry { "inline", inline_bkt[..] },
                storage_bplus::Entry { "key", "\x04\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" },
                storage_bplus::Entry { "meta", "\x05\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" }];
    storage_bplus::leaf(db, dirs); db[12304] = 1; db[12320] = 1; db[12336] = 1;
    let rows = [storage_bplus::Entry { "\0\0\0\0\0\0\0\x02_\0\0\0\0\0\0\0\0", "\x0a\x02ab\x10\x02\x18\x02\x20\x01\x2a\x01x" },
                storage_bplus::Entry { "\0\0\0\0\0\0\0\x02_\0\0\0\0\0\0\0\x01", "\x0a\x02a\xff\x10\x02\x18\x02\x20\x01" }];
    storage_bplus::leaf(db, rows);
    let metadata = [storage_bplus::Entry { "consistent_index", "\0\0\0\0\0\0\0\x07" },
                    storage_bplus::Entry { "finishedCompactRev", "\0\0\0\0\0\0\0\x02_\0\0\0\0\0\0\0\0" }];
    storage_bplus::leaf(db, metadata);
    storage_bplus::allocate(db, 6, 0, 0, 8192);
    assert(write_file_atomic(path, db));
    var raw = str(""); assert(read_file(path, raw));
    var irecs: storage_bplus::Record[>..] = []; var iimg = storage_bplus::Image { .. };
    assert(storage_bplus::scan_pages(raw[..6 * 4096], "inline", irecs, iimg) == 0 && irecs.len == 1);
    var result: storage_bplus::Live[>..] = []; var state = storage_bplus::Offline { .. };
    assert(storage_bplus::offline_range(raw, "a", true, 0, result, state) == 0 && state.consistent == 7 && state.current == 2 && state.compact == 2);
    assert(result.len == 1 && raw[result[0].value..result[0].end] == "x");
    assert(storage_bplus::offline_range(raw, "a\xff", false, 2, result, state) == 0 && result.len == 1);
    assert(storage_bplus::offline_range(raw, "a", false, 1, result, state) == 8);
    assert(storage_bplus::offline_range(raw, "a", false, 3, result, state) == 7);
    assert(storage_bplus::offline_range(raw, "a", false, 0, result, state) == 5 && result.len == 1);
    assert(storage_bplus::offline_range(raw[..20480], "a", true, 0, result, state) == 4 && result.len == 1);
}
