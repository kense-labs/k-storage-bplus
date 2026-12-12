import std;
import storage_bplus from "..";
import os;
fn main() {
    var dir = str(""); assert(temp_dir(dir)); let path = str(dir, "/bplus-", random_seed());
    var big = str(""); for i in 9000 { big.push((i % 251) as u8); }
    let names = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l"]; var rows: storage_bplus::Entry[>..] = [];
    for i in names.len { rows.push(storage_bplus::Entry { names[i], if i == 3 { big[..] } else { names[i] } }); }
    assert(storage_bplus::save(path, rows, 4) == 0); defer delete_file(path); var raw = str(""); assert(read_file(path, raw));
    for i in rows.len { var value = str(""); assert(storage_bplus::find_value(raw, names[i], value) == 0 && value[..] == rows[i].value); }
    var buf = str("keep"); assert(storage_bplus::find_value(raw, "z", buf) == 5 && buf == "keep");
    let old = str(raw); raw[21000] ^= 1; assert(storage_bplus::find_value(raw, "a", buf) == 4 && buf == "keep");
    for i in 16 { let n = (random_seed() % (old.len as u64)) as i64; assert(write_file_atomic(path, old[..n])); var cut = str(""); assert(read_file(path, cut) && storage_bplus::find_value(cut, "d", buf) == 4 && buf == "keep"); }
    assert(write_file_atomic(path, old)); rows[1].key = "a"; assert(storage_bplus::save(path, rows, 4) == 3);
    var replay = str(""); assert(read_file(path, replay) && replay == old && storage_bplus::find_value(replay, "d", buf) == 0 && buf[4..] == big[..]);
    assert(storage_bplus::bplus_diagnostic(4) == "invalid snapshot"); print("E2E OK");
}
