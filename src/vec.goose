// Directions, and places that need no more than 53 bits. They belong to `rays`.
import math;
namespace rays;

struct Vec { x: f64, y: f64, z: f64 }
fn dot(a: Vec, b: Vec) -> f64 { a.x * b.x + a.y * b.y + a.z * b.z }
fn cross(a: Vec, b: Vec) -> Vec { Vec { a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x } }
fn unit(a: Vec) -> Vec { a / sqrt(dot(a, a)) }
