package main

import "core:encoding/json"
import "core:math"
import rl "vendor:raylib"

canvas_focus_color :: proc(theme: ^Theme) -> rl.Color {
    // Kanagawa Wave crystalBlue and Lotus lotusBlue4.
    return rl.Color{0x4D, 0x69, 0x9B, 0xFF} if theme.data.light else rl.Color{0x7E, 0x9C, 0xD8, 0xFF}
}

canvas_segment_in_rect :: proc(a, b: [2]f32, rect: rl.Rectangle) -> (span: [2]f32, ok: bool) {
    if rect.width <= 0 || rect.height <= 0 || a == b do return
    low := [2]f32{rect.x, rect.y}
    high := low + [2]f32{rect.width, rect.height}
    delta := b - a
    span = {0, 1}
    for axis in 0..<2 {
        if delta[axis] == 0 {
            if a[axis] < low[axis] || a[axis] > high[axis] do return
            continue
        }
        enter := (low[axis] - a[axis]) / delta[axis]
        leave := (high[axis] - a[axis]) / delta[axis]
        span.x = max(span.x, min(enter, leave))
        span.y = min(span.y, max(enter, leave))
        if span.x >= span.y do return
    }
    return span, true
}

canvas_draw_covered_segment :: proc(a, b: [2]f32, cover: rl.Rectangle, color: rl.Color) {
    span, covered := canvas_segment_in_rect(a, b, cover)
    if !covered do return
    delta := b - a
    start, end := a + delta * span.x, a + delta * span.y
    start.x, end.x = clamp(start.x, cover.x, cover.x + cover.width), clamp(end.x, cover.x, cover.x + cover.width)
    start.y, end.y = clamp(start.y, cover.y, cover.y + cover.height), clamp(end.y, cover.y, cover.y + cover.height)
    length := math.sqrt(canvas_distance_squared(start, end))
    if length <= 0 do return
    interval :: 6
    offset := span.x * math.sqrt(canvas_distance_squared(a, b))
    first := math.ceil(offset / interval) * interval - offset
    for distance := first; distance <= length; distance += interval {
        rl.DrawCircleV(start + (end - start) * (distance / length), 1.25, color)
    }
}

canvas_draw_covered_node :: proc(board: ^Canvas, nodes: json.Array, index: int, view: rl.Rectangle, color: rl.Color) {
    node := nodes[index - 1].(json.Object)
    group := canvas_is_group(node)
    rect := canvas_rect(board, node)
    if !rl.CheckCollisionRecs(view, rect) do return
    inset := min(f32(1), rect.width * 0.25, rect.height * 0.25)
    x, y := rect.x + inset, rect.y + inset
    right, bottom := rect.x + rect.width - inset, rect.y + rect.height - inset
    corners := [4][2]f32{{x, y}, {right, y}, {right, bottom}, {x, bottom}}
    for item, i in nodes {
        if i + 1 == index do continue
        cover_node := item.(json.Object)
        cover_group := canvas_is_group(cover_node)
        // Group headers sit behind cards. Their interiors are translucent.
        if (cover_group && (!group || i + 1 < index)) || (!group && i + 1 < index) do continue
        cover := canvas_rect(board, cover_node)
        if cover_group do cover.height = canvas_group_header(board, cover_node).height * board.zoom
        if !rl.CheckCollisionRecs(rect, cover) do continue
        cover = rl.GetCollisionRec(view, cover)
        for corner, n in corners {
            canvas_draw_covered_segment(corner, corners[(n + 1) % len(corners)], cover, color)
        }
    }
}

canvas_draw_covered_edge :: proc(
    board: ^Canvas, nodes: json.Array, path: Canvas_Edge_Path, heads: [2]bool, view: rl.Rectangle, color: rl.Color,
) {
    ends := [2]int{0, path.count - 1}
    tails := [2]int{1, path.count - 2}
    wings: [2][2][2]f32
    active := heads
    for enabled, i in heads {
        if enabled do wings[i], active[i] = canvas_arrow_wings(path.points[ends[i]], path.points[tails[i]])
    }
    for item in nodes {
        node := item.(json.Object)
        if canvas_is_group(node) do continue
        cover := rl.GetCollisionRec(view, canvas_rect(board, node))
        if cover.width <= 0 || cover.height <= 0 do continue
        for i in 0..<path.count - 1 {
            canvas_draw_covered_segment(path.points[i], path.points[i + 1], cover, color)
        }
        for enabled, i in active {
            if !enabled do continue
            for wing in wings[i] do canvas_draw_covered_segment(path.points[ends[i]], wing, cover, color)
        }
    }
}
