package main

import "core:encoding/json"
import "core:math"
import rl "vendor:raylib"

canvas_yank_card :: proc(board: ^Canvas) {
    if board.selected != 0 {
        card := canvas_items(board, "nodes")[board.selected - 1].(json.Object)
        if !canvas_is_group(card) {
            json.destroy_value(board.yanked_card)
            board.yanked_card = json.clone_value(card).(json.Object)
            board.message = "Card yanked · p to paste"
            return
        }
    }
    board.message = "Select a card to yank"
}

canvas_paste_slot :: proc(board: ^Canvas, from: int, anchor: rl.Rectangle, size: [2]f32, grid: f32) -> rl.Rectangle {
    directions := [?]Canvas_Side{.RIGHT, .BOTTOM, .LEFT, .TOP}
    best: rl.Rectangle
    best_gap := max(f32)
    for side in directions {
        adjacent := canvas_adjacent_slot(anchor, size, side, grid)
        if side == .RIGHT || side == .LEFT do adjacent.y = anchor.y
        else do adjacent.x = anchor.x
        slot := canvas_place_card(board, from, adjacent, side, grid)
        if slot == adjacent do return slot

        gap: f32
        switch side {
            case .RIGHT: gap = slot.x - (anchor.x + anchor.width)
            case .BOTTOM: gap = slot.y - (anchor.y + anchor.height)
            case .LEFT: gap = anchor.x - (slot.x + slot.width)
            case .TOP: gap = anchor.y - (slot.y + slot.height)
        }
        if gap < best_gap {
            best, best_gap = slot, gap
        }
    }
    return best
}

canvas_paste_anchor :: proc(board: ^Canvas, screen: [2]f32) -> (anchor: rl.Rectangle, from: int, ok: bool) {
    nodes := canvas_items(board, "nodes")
    if board.selected_edge != 0 {
        edge := canvas_items(board, "edges")[board.selected_edge - 1].(json.Object)
        if path, routed := canvas_edge_path(board, nodes, edge); routed {
            point := (canvas_path_midpoint(path) - board.pan) / board.zoom
            source := board.node_indices[canvas_string(edge, "fromNode")]
            target := board.node_indices[canvas_string(edge, "toNode")]
            if canvas_parent(board, source) == canvas_parent(board, target) do from = source
            return {point.x, point.y, 0, 0}, from, true
        }
    }
    if board.selected == 0 do canvas_select_in_direction(board, {}, screen)
    from = board.selected
    if from == 0 do return
    return canvas_render_node_rect(board, nodes[from - 1].(json.Object)), from, true
}

canvas_paste_card :: proc(board: ^Canvas, size: [2]f32) {
    if board.yanked_card == nil {
        board.message = "Yank a card with yy first"
        return
    }
    anchor, from, anchored := canvas_paste_anchor(board, size)
    card := json.clone_value(board.yanked_card).(json.Object)
    rect := canvas_node_rect(card)
    dimensions := [2]f32{rect.width, rect.height}
    grid := f32(canvas_grid_step(board.zoom))
    position: [2]f32
    if !anchored {
        origin := (canvas_view_center(size) - board.pan) / board.zoom - dimensions / 2
        position = canvas_round_to_grid(origin, grid)
    } else {
        slot := canvas_paste_slot(board, from, anchor, dimensions, grid)
        position = {slot.x, slot.y}
    }
    canvas_set(&card, "x", i64(math.round(position.x)))
    canvas_set(&card, "y", i64(math.round(position.y)))
    board.selected = canvas_append_card(board, card, canvas_parent(board, from))
    board.selected_edge = 0
    canvas_reveal_node(board, board.selected, size)
}
