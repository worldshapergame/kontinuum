// Stage 0: a small program that the app translates and builds on the phone itself, and then compares with the same one that was built on a PC.
// It counts primes below n with a sieve, and mixes them into one number. Every wrong step changes the answer.
export fn trial(n: i64) -> i64 {
    var crossed: bool[>..] = [];
    for i in n { crossed.push(false); }
    var mixed: u64 = 14695981039346656037;
    var count = 0;
    for i in 2..n {
        if crossed[i] { continue; }
        count += 1;
        mixed = (mixed ^ (i as! u64)) * 1099511628211;
        var k = i * i;
        while k < n { crossed[k] = true; k += i; }
    }
    return count * 1000000 + (mixed % 1000000) as! i64;
}
