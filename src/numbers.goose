// Stage 0: the middle value of a list, and numbers as a person writes them.
import std;
namespace numbers;

// The value that `share` of the list stays below: 0.5 is the middle one. 0 for an empty list.
fn at_share(list: const f64[:], share: f64) -> f64 {
    if list.len == 0 { return 0; }
    var all: f64[>..] = [];
    all.append(list);
    sort(all[..]);
    let i = clamp((share * (all.len - 1) + 0.5) as i64, 0, all.len - 1);
    return all[i];
}
fn middle(list: const f64[:]) -> f64 { at_share(list, 0.5) }

// Lists that lie woven into one: every nth value, beginning with `which`.
fn every(list: const f64[:], n: i64, which: i64) -> f64[>..] {
    var out: f64[>..] = [];
    for i in list.len / n { out.push(list[i * n + which]); }
    return out;
}

fn put(out: u8[>..]&, v: f64, decimals: i64) { format_flt(out, v, decimals); }

// "1 234 567"
fn put_large(out: u8[>..]&, n: i64) {
    let digits = str(n);
    for c, i in digits {
        if i > 0 && (digits.len - i) % 3 == 0 { out.push(' '); }
        out.push(c);
    }
}
