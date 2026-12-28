use super::{Block, Scene};
use crate::core::{Attributes, Ray};
use glam::{DVec3, IVec3};

pub fn raycast(ray: Ray, scene: &Scene, mut range: (f64, f64)) -> Option<(Block, Attributes)> {
    let aabb = scene.aabb();
    let start = aabb.intersect(ray, range)?.t;
    let min_p = aabb.min().as_ivec3();
    let max_p = aabb.max().as_ivec3();

    let mut pos = ray.at(start).floor().as_ivec3();
    let mut step = IVec3::ZERO;
    let mut t_next = DVec3::INFINITY;
    let mut t_delta = DVec3::INFINITY;
    for i in 0..3 {
        let dir = ray.dir()[i];
        if dir.abs() < 1e-12 {
            continue;
        }
        step[i] = if dir > 0.0 { 1 } else { -1 };
        t_next[i] = ((pos[i] + step[i].max(0)) as f64 - ray.orig()[i]) / dir;
        t_delta[i] = 1.0 / dir.abs();
    }

    loop {
        if let Some(blk) = scene.get(pos)
            && let Some(attrib) = blk.aabb().intersect(ray, range)
        {
            return Some((blk, attrib));
        }

        let axis = if t_next.x <= t_next.y && t_next.x <= t_next.z {
            0
        } else if t_next.y <= t_next.z {
            1
        } else {
            2
        };
        if t_next[axis] > range.1 || step[axis] == 0 {
            return None;
        }
        pos[axis] += step[axis];
        t_next[axis] += t_delta[axis];
        if (step[axis] > 0 && pos[axis] >= max_p[axis])
            || (step[axis] < 0 && pos[axis] < min_p[axis])
        {
            return None;
        }
    }
}
