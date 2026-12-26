// Stage 0 without a phone: the same tests on a computer, without a window. For tests/run.py; its speed says nothing about a phone.
import std;
import phone;
import rays;
import numbers;

// Gives back how many things were wrong. `only`: one view, or -1 for all.
export fn pc_check(software: bool, only: i32) -> i32 {
    var text: u8[>..] = [];
    if !phone::gpu_open() || !rays::open(software) || !rays::find_ground() { phone::trouble(text); print(text); return 1; }
    phone::gpu_about(text);
    print(text);
    print("the ground is ", rays::world.ground / rays::UNIT, " m above the smooth ball");
    var wrong: i32 = 0;
    let why = rays::why();
    print("nodes after six rounds: ", why);
    if min(why.now, min(why.both, min(why.top, why.names))) < 7 { print("  WRONG: the tree does not grow"); wrong += 1; }
    if only < 0 { text.clear(); rays::beginning(text); print(text); }
    let all = rays::views();
    for v, i in all {
        if only >= 0 && only != i { continue; }
        let made = rays::build(v, 3, 10000);
        print(v.name, ": ", made);
        if made.full { print("  WRONG: the memory for nodes is too small"); wrong += 1; }
        for way in 1..rays::WAYS + 1 {
            let t = rays::tell(way);
            print("  way ", way, ": ", t);
            if way == 1 && !rays::is_right(t, rays::right(i, software)) { print("  WRONG: this is not the stone. Right is: ", rays::right(i, software)); wrong += 1; }
            if way > 1 && t.wrong > 0.5 { print("  WRONG: not the same picture as from zero"); wrong += 1; }
        }
        if phone::begin() {
            rays::picture(rays::ZERO, 0, 0, false);
            rays::picture(rays::HOLES, 1, 0, false);
            rays::world.slot = 1 - rays::world.slot;
            let p = rays::sunlight(rays::push(1, 0));
            phone::run(rays::world.pipes.shadow, p, rays::world.width / 16, (rays::world.height + 31) / 32); phone::then();
            rays::all(rays::world.pipes.shade, p); phone::then();
            phone::draw_last(p);
            phone::copy_picture(false, phone::TOLD);
            phone::end();
            phone::save(phone::TOLD, rays::world.pixels as i64 * 4, str("view", i, ".rgba"));
        }
        if software { print("  ms here, nothing like a phone: ", rays::try(1, 0), " ", rays::try(2, 0), " ", rays::try(3, 0), " ", rays::try(4, 0), " ", rays::rest(0)); }
    }
    text.clear();
    phone::trouble(text);
    if text.len > 0 { print("WRONG: ", text); wrong += 1; }
    phone::gpu_close();
    return wrong;
}
