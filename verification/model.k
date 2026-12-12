import std;
import storage_bplus from "..";
fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}
fn main() {
    let names = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"]; var k = 0;
    for n in 2..11 { for large in 5 { for mode in 3 {
        var rows: storage_bplus::Entry[>..] = [];
        for i in n { rows.push(storage_bplus::Entry { names[i], if i == large { "long-value" } else { "" } }); }
        if mode == 1 { rows[1].key = "a"; } if mode == 2 { rows[0].key = ""; }
        var out = storage_bplus::Split { left: -1, separator: "prior" }; let rc = storage_bplus::split_node(rows, out);
        let want = n >= 4 && mode == 0; var score = 10000; var best = -1;
        if want { for m in 2..n - 1 { let a = m * 17 + (if large < m { 10 } else { 0 }); let b = (n - m) * 17 + (if large >= m && large < n { 10 } else { 0 });
            let diff = if a > b { a - b } else { b - a }; if diff < score { score = diff; best = m; } } }
        law(k, want, rc == 0, if want { out.left == best && out.separator[..] == names[best] } else { out.left == -1 && out.separator[..] == "prior" }); k += 1;
    } } }
}
