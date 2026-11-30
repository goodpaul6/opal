package main

import "core:encoding/json"
import "core:fmt"
import "core:mem"
import "core:os"
import "core:strings"
import "core:testing"
import rl "vendor:raylib"

@(test)
test_canvas_pastes_yanked_card_beside_current_selection :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    screen := [2]f32{1200, 800}
    board.selected = canvas_add_card(&board, 1200, 0)
    source := canvas_items(&board, "nodes")[0].(json.Object)
    canvas_set(&source, "text", strings.clone("Draft"))
    canvas_set(&source, "color", strings.clone("4"))
    canvas_set(&source, "width", i64(280))
    canvas_set(&source, "height", i64(112))
    canvas_keyboard_key(&board, &ed, .Y, {}, screen)
    canvas_keyboard_key(&board, &ed, .Y, {}, screen)
    canvas_set(&source, "text", strings.clone("Changed after yank"))

    anchor := canvas_add_card(&board, -17, 31)
    canvas_add_card(&board, 280, 31) // Occupies the right lane.
    board.selected = anchor
    canvas_keyboard_key(&board, &ed, .P, {}, screen)
    testing.expect_value(t, board.selected, 4)
    testing.expect(t, !canvas_editor_active(&board))
    card := canvas_items(&board, "nodes")[3].(json.Object)
    testing.expect_value(t, canvas_node_rect(card), rl.Rectangle{-17, 224, 280, 112})
    testing.expect_value(t, canvas_string(card, "text"), "Draft")
    testing.expect_value(t, canvas_string(card, "color"), "4")
    testing.expect(t, canvas_string(card, "id") != canvas_string(source, "id"))

    canvas_keyboard_key(&board, &ed, .U, {}, screen)
    testing.expect_value(t, len(canvas_items(&board, "nodes")), 3)
    canvas_keyboard_key(&board, &ed, .R, {.CTRL}, screen)
    testing.expect_value(t, len(canvas_items(&board, "nodes")), 4)
}

@(test)
test_canvas_paste_aligned_with_selected_arrow :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    from := canvas_add_card(&board, 0, 10)
    to := canvas_add_card(&board, 900, 10)
    canvas_connect(&board, from, to, .RIGHT, .LEFT)
    board.selected = from
    canvas_yank_card(&board)
    board.selected, board.selected_edge = 0, 1
    canvas_paste_card(&board, {1200, 800})
    card := canvas_items(&board, "nodes")[2].(json.Object)
    testing.expect_value(t, canvas_node_rect(card), rl.Rectangle{616, 80, 252, 140})
    testing.expect_value(t, board.selected_edge, 0)
}

@(test)
test_canvas_paste_prefers_directions_in_order_and_finds_next_open_lane :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    from := canvas_add_card(&board, 0, 0)
    anchor := rl.Rectangle{0, 0, 252, 140}
    size := [2]f32{252, 140}
    placements := [?][2]f32{{308, 0}, {0, 196}, {-308, 0}, {0, -196}}
    for position in placements {
        slot := canvas_paste_slot(&board, from, anchor, size, 28)
        testing.expect_value(t, [2]f32{slot.x, slot.y}, position)
        canvas_add_card(&board, i64(position.x), i64(position.y))
    }
    slot := canvas_paste_slot(&board, from, anchor, size, 28)
    testing.expect_value(t, [2]f32{slot.x, slot.y}, [2]f32{0, 392})
}

@(test)
test_canvas_control_bracket_cancels_active_modes :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    theme: Theme
    size := [2]f32{800, 600}
    board.fit = false
    board.selected = canvas_add_card(&board, 0, 0)
    for key in ([?]rl.KeyboardKey{.G, .C, .C}) do canvas_keyboard_key(&board, &ed, key, {}, size)
    canvas_keyboard_key(&board, &ed, .LEFT_BRACKET, {.CTRL}, size)
    testing.expect_value(t, board.key_mode, Canvas_Key_Mode.NORMAL)
    testing.expect_value(t, board.selected, 1)

    canvas_begin_prompt(&board, .COMMAND)
    canvas_handle_input(&board, &ed, &theme, {.LEFT_BRACKET}, {'['}, {.CTRL}, 800, 600)
    testing.expect_value(t, board.prompt, Canvas_Prompt.NONE)
    testing.expect(t, canvas_open_color_picker(&board))
    canvas_handle_input(&board, &ed, &theme, {.LEFT_BRACKET}, {}, {.CTRL}, 800, 600)
    testing.expect(t, !board.color_picker_open)
}

@(test)
test_canvas_card_colors_apply_to_selection_and_round_trip :: proc(t: ^testing.T) {
    dir, err := os.make_directory_temp("", "opal-canvas-colors-*", context.temp_allocator)
    if !testing.expect(t, err == nil) do return
    defer os.remove_all(dir)
    path := os.join_path({dir, "colors.canvas"}, context.temp_allocator) or_else ""
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    first := canvas_add_card(&board, 0, 0)
    second := canvas_add_card(&board, 300, 0)
    third := canvas_add_card(&board, 600, 0)
    board.selected = first
    canvas_mouse_pick(&board, third, false)
    canvas_keyboard_key(&board, &ed, .SEMICOLON, {.SHIFT}, {800, 600})
    canvas_prompt_input(&board, &ed, {.ENTER}, {'c', 'o', 'l'}, {})
    testing.expect(t, board.color_picker_open)
    history := len(board.undo)
    theme: Theme
    canvas_color_picker_input(&board, &theme, {.J, .J, .J, .J, .J, .K, .ENTER}, 800, 600)
    testing.expect(t, !board.color_picker_open)
    canvas_set_selected_color(&board, .SAGE)
    testing.expect_value(t, len(board.undo), history + 1)
    nodes := canvas_items(&board, "nodes")
    testing.expect_value(t, canvas_string(nodes[first - 1].(json.Object), "color"), "4")
    testing.expect_value(t, canvas_string(nodes[second - 1].(json.Object), "color"), "")
    testing.expect_value(t, canvas_string(nodes[third - 1].(json.Object), "color"), "4")
    canvas_step_history(&board, false)
    nodes = canvas_items(&board, "nodes")
    testing.expect_value(t, canvas_string(nodes[first - 1].(json.Object), "color"), "")
    canvas_step_history(&board, true)
    if !testing.expect(t, canvas_save(&board, path)) do return

    loaded: Canvas
    canvas_init(&loaded)
    defer canvas_destroy(&loaded)
    if !testing.expect(t, canvas_open(&loaded, path)) do return
    loaded.selected = third
    testing.expect(t, canvas_open_color_picker(&loaded))
    testing.expect_value(t, loaded.color_choice, Canvas_Card_Color.SAGE)
    canvas_set_selected_color(&loaded, .DEFAULT)
    loaded_card := canvas_items(&loaded, "nodes")[third - 1].(json.Object)
    testing.expect(t, "color" not_in loaded_card)
}

@(test)
test_canvas_card_tints_adapt_to_theme_and_read_hex :: proc(t: ^testing.T) {
    data: Theme_Data
    dark, dark_ok := canvas_card_color_tint(&data, "5")
    data.light = true
    light, light_ok := canvas_card_color_tint(&data, "5")
    testing.expect(t, dark_ok && light_ok && dark != light)
    testing.expect_value(t, light, rl.Color{0x59, 0x7B, 0x75, 0xFF})
    hex, hex_ok := canvas_card_color_tint(&data, "#A65B33")
    testing.expect(t, hex_ok)
    testing.expect_value(t, hex, rl.Color{0xA6, 0x5B, 0x33, 0xFF})
}

@(test)
test_canvas_drops_mouse_selection_into_existing_group :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    size := [2]f32{1400, 900}
    board.selected = canvas_add_card(&board, 1008, 560)
    right := canvas_create_group(&board, size)
    first := canvas_add_card(&board, 0, 280)
    skipped := canvas_add_card(&board, 280, 280)
    last := canvas_add_card(&board, 560, 280)
    canvas_connect(&board, first, last, .RIGHT, .LEFT)
    board.selected = first
    nodes := canvas_items(&board, "nodes")
    original_group := canvas_node_rect(nodes[right - 1].(json.Object))
    original_card := canvas_node_rect(nodes[last - 1].(json.Object))
    original_history := len(board.undo)

    canvas_mouse_pick(&board, skipped, false)
    canvas_mouse_pick(&board, last, true)
    canvas_mouse_pick(&board, skipped, true)
    testing.expect_value(t, len(board.visual_nodes), 2)
    testing.expect(t, canvas_visual_contains(&board, first) && canvas_visual_contains(&board, last))
    testing.expect_value(t, board.selected, last)
    testing.expect(t, board.visual)
    testing.expect_value(t, len(board.undo), original_history)

    canvas_prepare_selection_drag(&board)
    change := Canvas_Geometry{last, false, canvas_drag_move_position(original_card, {480, 303}, board.zoom)}
    board.drag_geometry = change
    preview := canvas_positioned_node(&board, nodes[last - 1].(json.Object))
    testing.expect_value(t, preview.x, f32(1036))
    testing.expect_value(t, canvas_positioned_node(&board, nodes[first - 1].(json.Object)).x, f32(476))
    testing.expect_value(t, canvas_positioned_node(&board, nodes[skipped - 1].(json.Object)).x, f32(280))
    target := canvas_drop_group_at(&board, {1040, 592})
    testing.expect_value(t, target, right)
    canvas_finish_selection_drag(&board, change, target)
    testing.expect_value(t, board.selected, last)
    testing.expect_value(t, canvas_parent(&board, first), right)
    testing.expect_value(t, canvas_parent(&board, last), right)
    testing.expect_value(t, canvas_parent(&board, skipped), 0)
    testing.expect_value(t, canvas_node_rect(nodes[last - 1].(json.Object)), preview)
    testing.expect(t, canvas_contains_rect(canvas_node_rect(nodes[right - 1].(json.Object)), preview))
    testing.expect_value(t, len(canvas_items(&board, "edges")), 1)
    testing.expect_value(t, len(board.undo), original_history + 1)
    canvas_step_history(&board, false)
    restored := canvas_items(&board, "nodes")[right - 1].(json.Object)
    testing.expect_value(t, canvas_node_rect(restored), original_group)
    testing.expect_value(t, canvas_parent(&board, first), 0)
    testing.expect_value(t, canvas_node_rect(canvas_items(&board, "nodes")[last - 1].(json.Object)), original_card)
    canvas_step_history(&board, true)
    testing.expect_value(t, canvas_parent(&board, last), right)
}

@(test)
test_canvas_drag_skips_own_subgroup_as_drop_target :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    screen := [2]f32{800, 600}
    board.selected = canvas_add_card(&board, 280, 280)
    canvas_create_group(&board, screen)
    outer := canvas_create_group(&board, screen)
    inner := outer + 1
    canvas_mouse_pick(&board, inner, false)
    canvas_prepare_selection_drag(&board)
    testing.expect_value(t, canvas_parent(&board, inner), outer)
    testing.expect_value(t, len(board.drag_members), 1)
    testing.expect_value(t, board.drag_members[0], outer)
    inner_rect := canvas_rect(&board, canvas_items(&board, "nodes")[inner - 1].(json.Object))
    testing.expect_value(t, canvas_drop_group_at(&board, canvas_center(inner_rect)), 0)
    testing.expect_value(t, canvas_parent(&board, outer), 0)
}

@(test)
test_canvas_visual_enter_wraps_and_titles_a_group :: proc(t: ^testing.T) {
    dir, err := os.make_directory_temp("", "opal-canvas-group-*", context.temp_allocator)
    if !testing.expect(t, err == nil) do return
    defer os.remove_all(dir)
    path := os.join_path({dir, "plan.canvas"}, context.temp_allocator) or_else ""
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    size := [2]f32{1000, 720}
    first := canvas_add_card(&board, 84, 168)
    second := canvas_add_card(&board, 448, 168)
    canvas_connect(&board, first, second, .RIGHT, .LEFT)
    board.selected = first

    canvas_keyboard_key(&board, &ed, .V, {}, size)
    canvas_keyboard_key(&board, &ed, .L, {}, size)
    testing.expect_value(t, len(board.visual_nodes), 2)
    canvas_keyboard_key(&board, &ed, .ENTER, {}, size)
    testing.expect(t, !board.visual)
    nodes := canvas_items(&board, "nodes")
    if !testing.expect_value(t, len(nodes), 3) do return
    group := nodes[0].(json.Object)
    testing.expect_value(t, board.selected, 1)
    testing.expect_value(t, canvas_string(group, "type"), "group")
    testing.expect_value(t, canvas_parent(&board, 2), 1)
    testing.expect_value(t, canvas_parent(&board, 3), 1)
    testing.expect_value(t, canvas_string(group, "label"), "Group")

    canvas_keyboard_key(&board, &ed, .I, {}, size)
    testing.expect_value(t, ed.mode, Editor_Mode.INSERT)
    editor_begin_frame(&ed)
    editor_handle_charpress(&ed, '!')
    editor_end_frame(&ed)
    canvas_finish_editing(&board, &ed)
    testing.expect_value(t, canvas_string(group, "label"), "Group!")
    if !testing.expect(t, canvas_save(&board, path)) do return

    loaded: Canvas
    canvas_init(&loaded)
    defer canvas_destroy(&loaded)
    if !testing.expect(t, canvas_open(&loaded, path)) do return
    testing.expect_value(t, canvas_string(canvas_items(&loaded, "nodes")[0].(json.Object), "label"), "Group!")
    testing.expect_value(t, canvas_parent(&loaded, 2), 1)
    testing.expect_value(t, canvas_parent(&loaded, 3), 1)
    testing.expect_value(t, len(canvas_items(&loaded, "edges")), 1)
}

@(test)
test_canvas_nested_group_move_and_unwrap :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    size := [2]f32{1000, 720}
    board.selected = canvas_add_card(&board, 280, 280)
    child := canvas_items(&board, "nodes")[0].(json.Object)
    child_id := strings.clone(canvas_string(child, "id"), context.temp_allocator)
    inner_index := canvas_create_group(&board, size)
    inner := canvas_items(&board, "nodes")[inner_index - 1].(json.Object)
    inner_id := strings.clone(canvas_string(inner, "id"), context.temp_allocator)
    outer_index := canvas_create_group(&board, size)
    testing.expect_value(t, canvas_parent(&board, board.node_indices[inner_id]), outer_index)
    testing.expect_value(t, canvas_parent(&board, board.node_indices[child_id]), board.node_indices[inner_id])

    board.selected = board.node_indices[child_id]
    canvas_keyboard_key(&board, &ed, .G, {}, size)
    canvas_keyboard_key(&board, &ed, .P, {}, size)
    testing.expect_value(t, board.selected, board.node_indices[inner_id])
    canvas_keyboard_key(&board, &ed, .G, {}, size)
    canvas_keyboard_key(&board, &ed, .P, {}, size)
    testing.expect_value(t, board.selected, outer_index)
    before := canvas_node_rect(child)
    step := f32(canvas_grid_step(board.zoom))
    after := before
    after.x += step
    canvas_keyboard_key(&board, &ed, .M, {}, size)
    canvas_keyboard_key(&board, &ed, .L, {}, size)
    testing.expect_value(t, canvas_node_rect(child), before)
    testing.expect_value(t, canvas_positioned_node(&board, child), after)
    canvas_keyboard_key(&board, &ed, .ENTER, {}, size)
    testing.expect_value(t, canvas_node_rect(child), after)
    canvas_step_history(&board, false)
    testing.expect_value(t, canvas_node_rect(child), before)
    canvas_step_history(&board, true)
    testing.expect_value(t, canvas_node_rect(child), after)

    board.selected = outer_index
    canvas_keyboard_key(&board, &ed, .D, {}, size)
    testing.expect_value(t, len(canvas_items(&board, "nodes")), 2)
    testing.expect_value(t, canvas_parent(&board, board.node_indices[inner_id]), 0)
    testing.expect_value(t, canvas_parent(&board, board.node_indices[child_id]), board.node_indices[inner_id])
}

@(test)
test_canvas_marquee_and_drop_reparent :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    size := [2]f32{1000, 720}
    board.zoom = 1
    card := canvas_add_card(&board, 784, 224)
    canvas_select_marquee(&board, {42, 84, 600, 360})
    canvas_keyboard_key(&board, &ed, .ENTER, {}, size)
    group := board.selected
    testing.expect(t, group != card)

    canvas_finish_move(&board, {card, false, {140, 224}})
    testing.expect_value(t, canvas_parent(&board, card), group)
    minimum := canvas_resize_minimum(&board, group)
    testing.expect(t, minimum.x > CANVAS_MIN_CARD_W && minimum.y > CANVAS_MIN_CARD_H)
    canvas_finish_move(&board, {card, false, {784, 224}})
    testing.expect_value(t, canvas_parent(&board, card), 0)
    canvas_step_history(&board, false)
    testing.expect_value(t, canvas_parent(&board, card), group)
    canvas_step_history(&board, true)
    testing.expect_value(t, canvas_parent(&board, card), 0)
    canvas_step_history(&board, false)
    outer := canvas_items(&board, "nodes")[group - 1].(json.Object)
    before := canvas_node_rect(outer)
    canvas_finish_resize(&board, {card, true, {700, 140}})
    testing.expect(t, canvas_node_rect(outer).width > before.width)
    canvas_step_history(&board, false)
    outer = canvas_items(&board, "nodes")[group - 1].(json.Object)
    testing.expect_value(t, canvas_node_rect(outer), before)
    testing.expect_value(t, canvas_parent(&board, card), group)
}

@(test)
test_canvas_imports_nested_standard_groups :: proc(t: ^testing.T) {
    input :: `{"nodes": [
        {"id":"outer","type":"group","x":0,"y":0,"width":600,"height":600,"label":"Project"},
        {"id":"inner","type":"group","x":80,"y":80,"width":300,"height":300,"label":"Draft"},
        {"id":"card","type":"text","x":120,"y":140,"width":180,"height":100,"text":"Draft"},
        {"id":"root","type":"text","x":120,"y":140,"width":180,"height":100,"text":"Root","opalParent":""}
    ],"edges":[]}`
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    doc, ok := canvas_parse(transmute([]byte)string(input))
    if !testing.expect(t, ok) do return
    json.destroy_value(board.current.document)
    board.current.document = doc
    canvas_reindex(&board)
    canvas_import_groups(&board)
    testing.expect_value(t, canvas_parent(&board, 1), 0)
    testing.expect_value(t, canvas_parent(&board, 2), 1)
    testing.expect_value(t, canvas_parent(&board, 3), 2)
    testing.expect_value(t, canvas_parent(&board, 4), 0)
}

@(test)
test_canvas_commands_work_without_a_selection :: proc(t: ^testing.T) {
    dir, err := os.make_directory_temp("", "opal-canvas-commands-*", context.temp_allocator)
    if !testing.expect(t, err == nil) do return
    defer os.remove_all(dir)
    path := os.join_path({dir, "new board.canvas"}, context.temp_allocator) or_else ""
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    size := [2]f32{800, 450}
    canvas_add_card(&board, 0, 0)

    testing.expect(t, canvas_keyboard_key(&board, &ed, .SEMICOLON, {.SHIFT}, size))
    testing.expect_value(t, board.prompt, Canvas_Prompt.COMMAND)
    canvas_prompt_insert(&board, transmute([]byte)fmt.tprintf("w \"%s\"", path))
    canvas_prompt_input(&board, &ed, {.ENTER}, {}, {})
    testing.expect_value(t, board.prompt, Canvas_Prompt.NONE)
    testing.expect(t, os.exists(path))
    testing.expect(t, !canvas_dirty(&board, &ed))

    canvas_add_card(&board, 252, 0)
    canvas_keyboard_key(&board, &ed, .SEMICOLON, {.SHIFT}, size)
    canvas_prompt_input(&board, &ed, {.ENTER}, {'q'}, {})
    testing.expect_value(t, board.prompt, Canvas_Prompt.CLOSE)
    testing.expect(t, !board.exit_requested)
    canvas_prompt_input(&board, &ed, {.ESCAPE}, {}, {})
    canvas_keyboard_key(&board, &ed, .SEMICOLON, {.SHIFT}, size)
    canvas_prompt_input(&board, &ed, {.ENTER}, {'w', 'q'}, {})
    testing.expect(t, !canvas_dirty(&board, &ed))
    testing.expect(t, board.exit_requested)
}

@(test)
test_canvas_open_dirty_board_offers_save_and_discard :: proc(t: ^testing.T) {
    dir, err := os.make_directory_temp("", "opal-canvas-open-*", context.temp_allocator)
    if !testing.expect(t, err == nil) do return
    defer os.remove_all(dir)
    next := os.join_path({dir, "next.canvas"}, context.temp_allocator) or_else ""
    prior := os.join_path({dir, "prior.canvas"}, context.temp_allocator) or_else ""
    missing := os.join_path({dir, "missing.canvas"}, context.temp_allocator) or_else ""
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    size := [2]f32{800, 450}
    canvas_add_card(&board, 0, 0)
    if !testing.expect(t, canvas_save(&board, next)) do return
    draft: Canvas
    canvas_init(&draft)
    defer canvas_destroy(&draft)
    canvas_add_card(&draft, 0, 0)
    canvas_add_card(&draft, 252, 0)

    canvas_open_prompt(&draft)
    canvas_prompt_insert(&draft, transmute([]byte)next)
    canvas_prompt_input(&draft, &ed, {.ENTER}, {}, {})
    testing.expect_value(t, draft.prompt, Canvas_Prompt.CONFIRM_OPEN)
    canvas_prompt_input(&draft, &ed, {.ESCAPE}, {}, {})
    testing.expect_value(t, draft.pending_open, "")
    testing.expect_value(t, len(canvas_items(&draft, "nodes")), 2)

    canvas_keyboard_key(&draft, &ed, .SEMICOLON, {.SHIFT}, size)
    canvas_prompt_insert(&draft, transmute([]byte)fmt.tprintf("e! \"%s\"", missing))
    canvas_prompt_input(&draft, &ed, {.ENTER}, {}, {})
    testing.expect_value(t, draft.prompt, Canvas_Prompt.NONE)
    testing.expect_value(t, len(canvas_items(&draft, "nodes")), 2)
    testing.expect(t, canvas_dirty(&draft, &ed))

    canvas_open_prompt(&draft)
    canvas_prompt_insert(&draft, transmute([]byte)next)
    canvas_prompt_input(&draft, &ed, {.ENTER}, {}, {})
    canvas_prompt_input(&draft, &ed, {.ENTER}, {}, {})
    testing.expect_value(t, draft.prompt, Canvas_Prompt.SAVE)
    canvas_prompt_insert(&draft, transmute([]byte)prior)
    canvas_prompt_input(&draft, &ed, {.ENTER}, {}, {})
    testing.expect(t, os.exists(prior))
    testing.expect_value(t, len(canvas_items(&draft, "nodes")), 1)
    testing.expect_value(t, draft.pending_open, "")

    canvas_add_card(&draft, 252, 0)
    canvas_open_prompt(&draft)
    canvas_prompt_insert(&draft, transmute([]byte)next)
    canvas_prompt_input(&draft, &ed, {.ENTER}, {}, {})
    canvas_prompt_input(&draft, &ed, {.D}, {}, {})
    testing.expect_value(t, len(canvas_items(&draft, "nodes")), 1)
    testing.expect(t, !canvas_dirty(&draft, &ed))

    canvas_add_card(&draft, 252, 0)
    canvas_add_card(&draft, 504, 0)
    canvas_keyboard_key(&draft, &ed, .SEMICOLON, {.SHIFT}, size)
    canvas_prompt_insert(&draft, transmute([]byte)fmt.tprintf("e! \"%s\"", prior))
    canvas_prompt_input(&draft, &ed, {.ENTER}, {}, {})
    testing.expect_value(t, draft.prompt, Canvas_Prompt.NONE)
    testing.expect_value(t, len(canvas_items(&draft, "nodes")), 2)
    testing.expect(t, !canvas_dirty(&draft, &ed))
}

@(test)
test_canvas_markdown_cards_round_trip :: proc(t: ^testing.T) {
    dir, dir_err := os.make_directory_temp("", "opal-canvas-*", context.temp_allocator)
    if !testing.expect(t, dir_err == nil) do return
    defer os.remove_all(dir)
    path := os.join_path({dir, "draft.canvas"}, context.temp_allocator) or_else ""

    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    first := canvas_add_card(&board, -120, 50)
    second := canvas_add_card(&board, 180, 70)
    canvas_connect(&board, first, second, .RIGHT, .LEFT)

    ed: Editor
    board.selected_edge = 1
    canvas_edit_edge(&board, &ed, 1)
    testing.expect_value(t, board.editing_edge, 1)
    testing.expect_value(t, ed.mode, Editor_Mode.INSERT)
    editor_begin_frame(&ed)
    label := [?]rune{'C', 'a', 'f', 'é'}
    for ch in label do editor_handle_charpress(&ed, ch)
    editor_handle_keypress(&ed, .ENTER, {})
    editor_handle_charpress(&ed, '2')
    editor_end_frame(&ed)
    canvas_finish_editing(&board, &ed)
    canvas_step_history(&board, false)
    testing.expect_value(t, canvas_string(canvas_items(&board, "edges")[0].(json.Object), "label"), "")
    canvas_step_history(&board, true)

    canvas_edit_card(&board, &ed, first, true)
    testing.expect(t, !board.expanded)
    testing.expect_value(t, canvas_editor_bounds(&board), rl.Rectangle{-110, 59, CANVAS_CARD_W - 20, CANVAS_CARD_H - 18})
    editor_begin_frame(&ed)
    editor_insert_text(&ed, "# Outline\n\nA **draft** with café.\n")
    caret := ed.state.selection
    canvas_toggle_expanded(&board, &ed)
    testing.expect(t, board.expanded)
    canvas_toggle_expanded(&board, &ed)
    testing.expect(t, !board.expanded)
    testing.expect_value(t, ed.mode, Editor_Mode.INSERT)
    testing.expect_value(t, ed.state.selection, caret)
    editor_handle_keypress(&ed, .ESCAPE, {})
    editor_handle_keypress(&ed, .U, {})
    testing.expect_value(t, editor_get_text(&ed), "")
    editor_handle_keypress(&ed, .R, {.CTRL})
    editor_end_frame(&ed)
    testing.expect(t, canvas_dirty(&board, &ed))
    canvas_finish_editing(&board, &ed)

    if !testing.expect(t, canvas_save(&board, path)) do return
    testing.expect(t, !canvas_dirty(&board, &ed))

    loaded: Canvas
    canvas_init(&loaded)
    defer canvas_destroy(&loaded)
    if !testing.expect(t, canvas_open(&loaded, path)) do return
    nodes := canvas_items(&loaded, "nodes")
    edges := canvas_items(&loaded, "edges")
    if !testing.expect_value(t, len(nodes), 2) || !testing.expect_value(t, len(edges), 1) do return
    testing.expect_value(t, canvas_coord(nodes[0].(json.Object), "x"), f32(-120))
    testing.expect_value(t, canvas_string(nodes[1].(json.Object), "text"), "")
    testing.expect_value(t, canvas_string(edges[0].(json.Object), "toNode"),
                         canvas_string(nodes[1].(json.Object), "id"))
    testing.expect_value(t, canvas_string(edges[0].(json.Object), "label"), "Café\n2")
    loaded.selected_edge = 1
    canvas_edit_edge(&loaded, &ed, 1)
    testing.expect_value(t, editor_get_text(&ed), "Café\n2")
    editor_begin_frame(&ed)
    ed.state.selection = {0, len(ed.sb.buf)}
    editor_delete_selection(&ed)
    editor_end_frame(&ed)
    canvas_finish_editing(&loaded, &ed)
    testing.expect_value(t, canvas_string(edges[0].(json.Object), "label"), "")
    canvas_step_history(&loaded, false)
    canvas_edit_card(&loaded, &ed, first)
    testing.expect_value(t, ed.mode, Editor_Mode.NORMAL)
    testing.expect_value(t, editor_get_text(&ed), "# Outline\n\nA **draft** with café.\n")
    canvas_finish_editing(&loaded, &ed)

    loaded.selected = second
    testing.expect(t, canvas_keyboard_key(&loaded, &ed, .D, {}, {800, 450}))
    testing.expect_value(t, len(canvas_items(&loaded, "nodes")), 1)
    testing.expect_value(t, len(canvas_items(&loaded, "edges")), 0)
    canvas_step_history(&loaded, false)
    testing.expect_value(t, len(canvas_items(&loaded, "nodes")), 2)
    testing.expect_value(t, len(canvas_items(&loaded, "edges")), 1)
    testing.expect(t, !canvas_dirty(&loaded, &ed))
    canvas_step_history(&loaded, true)
    testing.expect(t, canvas_dirty(&loaded, &ed))
    if !testing.expect(t, canvas_save(&loaded, path)) do return
    testing.expect(t, !canvas_save(&board, path)) // The other editor changed the saved version.
}

@(test)
test_canvas_move_resize_and_zoom_do_not_allocate :: proc(t: ^testing.T) {
    tracking: mem.Tracking_Allocator
    mem.tracking_allocator_init(&tracking, context.allocator)
    defer mem.tracking_allocator_destroy(&tracking)
    context.allocator = mem.tracking_allocator(&tracking)
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    node := canvas_add_card(&board, 10, 20)
    card := canvas_items(&board, "nodes")[0].(json.Object)

    allocations := tracking.total_allocation_count
    for i in 1..=128 {
        board.drag_geometry = Canvas_Geometry{node, false, {json.Integer(10 + i), 20}}
        testing.expect_value(t, canvas_positioned_node(&board, card).x, f32(10 + i))
        canvas_zoom_at(&board, {200, 150}, -1 if i % 2 == 0 else 1)
    }
    canvas_finish_move(&board, board.drag_geometry.?)
    board.drag_geometry = Canvas_Geometry{node, true, {320, 150}}
    testing.expect_value(t, canvas_positioned_node(&board, card).width, f32(320))
    board.drag_geometry = Canvas_Geometry{node, true, {325, 155}}
    canvas_finish_resize(&board, board.drag_geometry.?)
    board.drag_geometry = nil
    testing.expect_value(t, tracking.total_allocation_count - allocations, i64(0))
    testing.expect_value(t, len(board.undo), 3)
    testing.expect_value(t, canvas_coord(card, "x"), f32(138))
    testing.expect_value(t, canvas_coord(card, "width"), f32(325))
    canvas_step_history(&board, false)
    testing.expect_value(t, canvas_coord(card, "width"), f32(252))
    canvas_step_history(&board, false)
    testing.expect_value(t, canvas_coord(card, "x"), f32(10))
    canvas_step_history(&board, false)
    testing.expect_value(t, len(canvas_items(&board, "nodes")), 0)
    for _ in 0..<3 do canvas_step_history(&board, true)
    testing.expect_value(t, canvas_coord(card, "x"), f32(138))
    testing.expect_value(t, canvas_coord(card, "width"), f32(325))
}

@(test)
test_canvas_rasters_wait_for_zoom_to_settle_and_reuse_recent_sizes :: proc(t: ^testing.T) {
    board: Canvas
    board.zoom = 1
    theme := Theme{pixel_scale = {2, 2}}
    theme.fonts[.BODY].baseSize = 20
    canvas_zoom_at(&board, {200, 150}, 1, 10)
    testing.expect(t, board.zoom_settle_at > 10)
    testing.expect(t, canvas_render_rasters(&board, &theme) == nil)

    board.zoom_settle_at = 0
    first_zoom := board.zoom
    first := canvas_render_rasters(&board, &theme)
    if !testing.expect(t, first != nil) do return
    testing.expect_value(t, first.body_pixels, i32(46))
    testing.expect(t, first.prepare)
    canvas_zoom_at(&board, {200, 150}, 1, 11)
    testing.expect(t, canvas_render_rasters(&board, &theme) == first && !first.prepare)

    board.zoom_settle_at = 0
    second := canvas_render_rasters(&board, &theme)
    testing.expect(t, second != nil && second != first)
    board.zoom = first_zoom
    testing.expect(t, canvas_render_rasters(&board, &theme) == first && first.prepare)
}

@(test)
test_canvas_preserves_imported_fields :: proc(t: ^testing.T) {
    input :: `{
        "nodes": [
            {"id":"image","type":"file","x":-5,"y":10,"width":240,"height":80,"file":"sketch.png","color":"4"},
            {"id":"idea","type":"text","x":260,"y":10,"width":200,"height":100,"text":"## Idea","extension":{"tag":"keep"}}
        ],
        "edges":[{"id":"link","fromNode":"image","toNode":"idea","label":"notes"}],
        "extension":true
    }`
    document, ok := canvas_parse(transmute([]byte)string(input))
    if !testing.expect(t, ok) do return
    defer json.destroy_value(document)
    encoded, err := json.marshal(document, {spec = .JSON}, context.temp_allocator)
    if !testing.expect(t, err == nil) do return
    round_trip, valid := canvas_parse(encoded)
    if !testing.expect(t, valid) do return
    defer json.destroy_value(round_trip)
    nodes := round_trip["nodes"].(json.Array)
    testing.expect_value(t, canvas_string(nodes[0].(json.Object), "file"), "sketch.png")
    extra := nodes[1].(json.Object)["extension"].(json.Object)
    testing.expect_value(t, canvas_string(extra, "tag"), "keep")
    testing.expect_value(t, round_trip["extension"].(json.Boolean), true)
}

@(test)
test_canvas_keyboard_opens_inline_or_expanded :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    defer if board.editing != 0 do canvas_finish_editing(&board, &ed)

    screen := [2]f32{800, 450}
    board.zoom, board.pan = 0.5, {401.5, 237.25}
    testing.expect(t, canvas_keyboard_key(&board, &ed, .I, {}, screen))
    testing.expect_value(t, len(canvas_items(&board, "nodes")), 1)
    testing.expect_value(t, board.selected, 1)
    testing.expect(t, !canvas_editor_active(&board))
    testing.expect(t, canvas_keyboard_key(&board, &ed, .I, {}, screen))
    testing.expect_value(t, board.editing, 1)
    testing.expect_value(t, ed.mode, Editor_Mode.INSERT)
    testing.expect(t, !board.expanded)
    testing.expect_value(t, board.zoom, f32(0.5))
    grid := canvas_grid_step(board.zoom)
    node := canvas_active_card(&board)
    for key in ([?]string{"x", "y", "width", "height"}) {
        testing.expect_value(t, node[key].(json.Integer) %% grid, i64(0))
    }
    screen_step := f32(grid) * board.zoom
    view_grid := (board.pan - [2]f32{0, CANVAS_BAR}) / screen_step
    testing.expect_value(t, view_grid, canvas_round_to_grid(view_grid, 1))
    offset := canvas_center(canvas_rect(&board, node)) - canvas_view_center(screen)
    testing.expect(t, abs(offset.x) <= screen_step / 2 && abs(offset.y) <= screen_step / 2)

    canvas_finish_editing(&board, &ed)
    testing.expect(t, canvas_keyboard_key(&board, &ed, .ENTER, {.CMD, .SHIFT}, {800, 450}))
    testing.expect_value(t, len(canvas_items(&board, "nodes")), 1)
    testing.expect_value(t, board.editing, 1)
    testing.expect_value(t, ed.mode, Editor_Mode.NORMAL)
    testing.expect(t, board.expanded)

    canvas_finish_editing(&board, &ed)
    testing.expect(t, canvas_keyboard_key(&board, &ed, .A, {}, screen))
    testing.expect_value(t, board.selected, 2)
    testing.expect(t, !canvas_editor_active(&board))
    right := canvas_node_rect(canvas_items(&board, "nodes")[1].(json.Object))
    first := canvas_node_rect(node)
    testing.expect_value(t, right.y, first.y)
    testing.expect_value(t, [2]f32{right.width, right.height}, [2]f32{first.width, first.height})
    testing.expect_value(t, i64(right.x) %% grid, i64(0))
    testing.expect(t, right.x > first.x + first.width)
}

@(test)
test_canvas_focus_centers_without_zooming :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    size := [2]f32{584, 412}
    canvas_add_card(&board, 0, 0)
    board.selected = canvas_add_card(&board, 600, 90)
    board.fit = false
    board.zoom = 1.5
    canvas_connect(&board, 1, 2, .RIGHT, .LEFT)
    node := canvas_items(&board, "nodes")[board.selected - 1].(json.Object)
    revision := board.current.revision

    canvas_keyboard_key(&board, &ed, .F, {}, size)
    testing.expect_value(t, board.zoom, f32(1.5))
    testing.expect_value(t, canvas_center(canvas_rect(&board, node)), canvas_view_center(size))
    testing.expect_value(t, board.selected, 2)
    testing.expect_value(t, board.current.revision, revision)

    canvas_keyboard_key(&board, &ed, .ESCAPE, {}, size)
    board.selected_edge = 1
    canvas_keyboard_key(&board, &ed, .F, {}, size)
    edge := canvas_items(&board, "edges")[0].(json.Object)
    path, ok := canvas_edge_path(&board, canvas_items(&board, "nodes"), edge)
    testing.expect(t, ok)
    testing.expect_value(t, canvas_path_midpoint(path), canvas_view_center(size))
    testing.expect_value(t, board.zoom, f32(1.5))

    canvas_keyboard_key(&board, &ed, .ESCAPE, {}, size)
    canvas_keyboard_key(&board, &ed, .F, {}, size)
    testing.expect_value(t, board.zoom, f32(1.5))
    canvas_keyboard_key(&board, &ed, .F, {.SHIFT}, size)
    testing.expect(t, board.zoom < 1)
    testing.expect_value(t, board.selected, 0)
}

@(test)
test_canvas_keyboard_navigation_nudge_and_cancel :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    size := [2]f32{800, 450}
    root := canvas_add_card(&board, 50, 100)
    right := canvas_add_card(&board, 900, 100)
    canvas_add_card(&board, 50, 300)
    board.selected = root

    canvas_keyboard_key(&board, &ed, .E, {}, size)
    testing.expect_value(t, board.selected, right)
    testing.expect(t, board.pan.x < 0)
    canvas_keyboard_key(&board, &ed, .B, {}, size)
    testing.expect_value(t, board.selected, root)
    canvas_keyboard_key(&board, &ed, .L, {}, size)
    testing.expect_value(t, board.selected, right)
    card := canvas_items(&board, "nodes")[right - 1].(json.Object)
    screen_x := canvas_rect(&board, card).x
    canvas_keyboard_key(&board, &ed, .M, {}, size)
    canvas_keyboard_key(&board, &ed, .H, {}, size)
    testing.expect_value(t, canvas_rect(&board, card).x, screen_x - 4)
    testing.expect_value(t, canvas_coord(card, "x"), f32(900))
    canvas_keyboard_key(&board, &ed, .ESCAPE, {}, size)
    testing.expect_value(t, canvas_rect(&board, card).x, screen_x)

    previous_undo := len(board.undo)
    canvas_keyboard_key(&board, &ed, .M, {}, size)
    canvas_keyboard_key(&board, &ed, .H, {}, size)
    canvas_keyboard_key(&board, &ed, .H, {}, size)
    canvas_keyboard_key(&board, &ed, .ENTER, {}, size)
    testing.expect_value(t, len(board.undo), previous_undo + 1)
    testing.expect_value(t, canvas_coord(card, "x"), f32(868))
    canvas_keyboard_key(&board, &ed, .U, {}, size)
    testing.expect_value(t, canvas_coord(card, "x"), f32(900))
}

@(test)
test_canvas_directional_prefixes_place_cards_with_optional_edges :: proc(t: ^testing.T) {
    size := [2]f32{800, 600}
    keys := [?]rl.KeyboardKey{.H, .J, .K, .L}
    expected := [?][2]f32{{-308, 0}, {0, 196}, {0, -196}, {308, 0}}
    ports := [?][2]string{{"left", "right"}, {"bottom", "top"}, {"top", "bottom"}, {"right", "left"}}
    for connected in ([?]bool{false, true}) {
        for key, i in keys {
            board: Canvas
            canvas_init(&board)
            defer canvas_destroy(&board)
            ed: Editor
            board.selected = canvas_add_card(&board, 0, 0)
            canvas_keyboard_key(&board, &ed, .G, {}, size)
            if connected {
                canvas_keyboard_key(&board, &ed, .C, {}, size)
                canvas_keyboard_key(&board, &ed, .C, {}, size)
            }
            canvas_keyboard_key(&board, &ed, key, {}, size)
            testing.expect_value(t, board.selected, 2)
            testing.expect(t, !canvas_editor_active(&board))
            nodes := canvas_items(&board, "nodes")
            if !testing.expect_value(t, len(nodes), 2) do continue
            card := nodes[1].(json.Object)
            testing.expect_value(t, [2]f32{canvas_coord(card, "x"), canvas_coord(card, "y")}, expected[i])
            edges := canvas_items(&board, "edges")
            if connected {
                if !testing.expect_value(t, len(edges), 1) do continue
                edge := edges[0].(json.Object)
                testing.expect_value(t, canvas_string(edge, "fromSide"), ports[i][0])
                testing.expect_value(t, canvas_string(edge, "toSide"), ports[i][1])
            } else {
                testing.expect_value(t, len(edges), 0)
            }
        }
    }
}

@(test)
test_canvas_chains_new_cards_until_insert_is_requested :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    board.fit = false
    board.selected = canvas_add_card(&board, 0, 0)
    ed: Editor
    theme: Theme
    canvas_handle_input(&board, &ed, &theme, {.G, .C, .C, .L, .G, .C, .C, .L}, {}, {}, 800, 600)
    testing.expect_value(t, board.selected, 3)
    testing.expect_value(t, len(canvas_items(&board, "edges")), 2)
    testing.expect(t, !canvas_editor_active(&board))

    canvas_handle_input(&board, &ed, &theme, {.I}, {}, {}, 800, 600)
    defer if canvas_editor_active(&board) do canvas_finish_editing(&board, &ed)
    testing.expect_value(t, board.editing, 3)
    testing.expect_value(t, ed.mode, Editor_Mode.INSERT)
}

@(test)
test_canvas_keyboard_creates_and_connects_markdown_cards :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    size := [2]f32{800, 450}
    root := canvas_add_card(&board, 50, 200)
    board.selected = root
    canvas_keyboard_key(&board, &ed, .O, {.SHIFT}, size)
    testing.expect(t, !canvas_editor_active(&board))
    nodes := canvas_items(&board, "nodes")
    above := nodes[1].(json.Object)
    testing.expect_value(t, canvas_coord(above, "x"), f32(56))
    testing.expect_value(t, canvas_coord(above, "y"), f32(0))

    canvas_keyboard_key(&board, &ed, .I, {}, size)
    testing.expect_value(t, ed.mode, Editor_Mode.INSERT)
    editor_begin_frame(&ed)
    editor_handle_keypress(&ed, .LEFT_BRACKET, {.CTRL})
    testing.expect(t, !board.finish_editing)
    editor_handle_keypress(&ed, .LEFT_BRACKET, {.CTRL})
    testing.expect(t, board.finish_editing)
    editor_end_frame(&ed)
    canvas_finish_editing(&board, &ed)
    canvas_keyboard_key(&board, &ed, .J, {}, size)
    testing.expect_value(t, board.selected, root)
    canvas_keyboard_key(&board, &ed, .G, {}, size)
    canvas_keyboard_key(&board, &ed, .C, {}, size)
    testing.expect_value(t, board.key_mode, Canvas_Key_Mode.CONNECT)
    canvas_keyboard_key(&board, &ed, .C, {}, size)
    testing.expect_value(t, board.key_mode, Canvas_Key_Mode.CONNECT_CREATE)
    canvas_keyboard_key(&board, &ed, .K, {.SHIFT}, size)
    canvas_keyboard_key(&board, &ed, .L, {}, size)
    testing.expect(t, !canvas_editor_active(&board))
    testing.expect_value(t, board.selected, 3)
    testing.expect_value(t, board.key_mode, Canvas_Key_Mode.NORMAL)

    nodes = canvas_items(&board, "nodes")
    right := nodes[2].(json.Object)
    edges := canvas_items(&board, "edges")
    if !testing.expect_value(t, len(edges), 1) do return
    edge := edges[0].(json.Object)
    testing.expect_value(t, canvas_coord(right, "x"), f32(364))
    testing.expect_value(t, canvas_string(edge, "toNode"), canvas_string(right, "id"))
    testing.expect_value(t, canvas_string(edge, "fromSide"), "right")
    testing.expect_value(t, canvas_string(edge, "toSide"), "top")

    canvas_keyboard_key(&board, &ed, .U, {}, size)
    testing.expect_value(t, len(canvas_items(&board, "nodes")), 2)
    testing.expect_value(t, len(canvas_items(&board, "edges")), 0)
    canvas_keyboard_key(&board, &ed, .R, {.CTRL}, size)
    testing.expect_value(t, len(canvas_items(&board, "nodes")), 3)
    testing.expect_value(t, len(canvas_items(&board, "edges")), 1)

    board.selected = root
    canvas_keyboard_key(&board, &ed, .G, {}, size)
    canvas_keyboard_key(&board, &ed, .C, {}, size)
    canvas_keyboard_key(&board, &ed, .L, {}, size)
    testing.expect_value(t, board.selected, 3)
    canvas_keyboard_key(&board, &ed, .H, {}, size)
    testing.expect_value(t, board.selected, root)
    canvas_keyboard_key(&board, &ed, .K, {}, size)
    testing.expect_value(t, board.selected, 2)
    testing.expect_value(t, len(canvas_items(&board, "nodes")), 3)
    testing.expect_value(t, len(canvas_items(&board, "edges")), 1)
    canvas_keyboard_key(&board, &ed, .L, {.ALT}, size)
    canvas_keyboard_key(&board, &ed, .H, {.SHIFT}, size)
    canvas_keyboard_key(&board, &ed, .ENTER, {}, size)
    testing.expect_value(t, len(canvas_items(&board, "edges")), 2)
    new_edge := canvas_items(&board, "edges")[1].(json.Object)
    testing.expect_value(t, canvas_string(new_edge, "fromSide"), "right")
    testing.expect_value(t, canvas_string(new_edge, "toSide"), "left")
    testing.expect_value(t, board.selected_edge, 2)
    canvas_keyboard_key(&board, &ed, .TAB, {}, size)
    canvas_keyboard_key(&board, &ed, .ENTER, {}, size)
    testing.expect_value(t, board.editing_edge, 1)
    testing.expect_value(t, board.selected_edge, 1)
    canvas_finish_editing(&board, &ed)
    canvas_keyboard_key(&board, &ed, .D, {}, size)
    testing.expect_value(t, len(canvas_items(&board, "nodes")), 3)
    testing.expect_value(t, len(canvas_items(&board, "edges")), 1)
}

@(test)
test_canvas_mouse_can_choose_far_side_of_a_card :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    board.selected = canvas_add_card(&board, 20, 100)
    target := canvas_add_card(&board, 400, 100)
    nodes := canvas_items(&board, "nodes")
    a := canvas_rect(&board, nodes[0].(json.Object))
    b := canvas_rect(&board, nodes[1].(json.Object))
    index, top := canvas_connection_target(&board, nodes, canvas_anchor(b, .TOP) - [2]f32{0, 3})
    testing.expect_value(t, index, target)
    testing.expect_value(t, top, Canvas_Side.TOP)
    dest, right := canvas_connection_target(&board, nodes, canvas_anchor(b, .RIGHT) + [2]f32{3, 0})
    testing.expect_value(t, dest, target)
    testing.expect_value(t, right, Canvas_Side.RIGHT)
    path := canvas_route_edge(a, b, .RIGHT, right)
    testing.expect_value(t, path.points[path.count - 1], canvas_anchor(b, .RIGHT))
    testing.expect(t, path.points[path.count - 2].x > b.x + b.width)
    for i in 0..<path.count - 1 {
        testing.expect(t, !canvas_edge_segment_overlaps(path.points[i], path.points[i + 1], a))
        testing.expect(t, !canvas_edge_segment_overlaps(path.points[i], path.points[i + 1], b))
    }
    testing.expect(t, canvas_hit_path(path, canvas_path_midpoint(path)))
}

@(test)
test_canvas_covered_outline_only_spans_occluding_rectangle :: proc(t: ^testing.T) {
    rect := rl.Rectangle{30, 30, 40, 40}
    for segment in ([?][2][2]f32{{{0, 50}, {100, 50}}, {{50, 100}, {50, 0}}, {{0, 0}, {100, 100}}}) {
        span, ok := canvas_segment_in_rect(segment[0], segment[1], rect)
        testing.expect(t, ok)
        testing.expect_value(t, span, [2]f32{0.3, 0.7})
    }
    _, outside := canvas_segment_in_rect({0, 22}, {100, 22}, rect)
    _, touching := canvas_segment_in_rect({0, 30}, {30, 30}, rect)
    testing.expect(t, !outside && !touching)
}

@(test)
test_canvas_wraparound_edge_stays_on_same_side_through_zoom_and_pan :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    from := canvas_add_card(&board, 415, 171)
    to := canvas_add_card(&board, -31, 171)
    canvas_connect(&board, from, to, .RIGHT, .LEFT)
    nodes := canvas_items(&board, "nodes")
    edge := canvas_items(&board, "edges")[0].(json.Object)
    reference, ok := canvas_edge_path(&board, nodes, edge)
    if !testing.expect(t, ok && reference.count == 6) do return
    testing.expect(t, canvas_path_midpoint(reference).y < 171)

    for zoom, i in ([?]f32{0.12, 0.29, 0.58, 0.8, 1.37, 3}) {
        board.zoom, board.pan = zoom, {353.25 * f32(i), -204.75 * f32(i)}
        path, routed := canvas_edge_path(&board, nodes, edge)
        if !testing.expect(t, routed && path.count == reference.count) do return
        testing.expect(t, canvas_path_midpoint(path).y < 171 * zoom + board.pan.y)
        for point, index in path.points[:path.count] {
            expected := reference.points[index] * zoom + board.pan
            testing.expect(t, canvas_distance_squared(point, expected) < 0.001)
        }
    }
}

@(test)
test_canvas_navigation_crosses_cards_and_arrows :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    screen := [2]f32{800, 450}
    left := canvas_add_card(&board, 0, 210)
    middle := canvas_add_card(&board, 360, 210)
    right := canvas_add_card(&board, 850, 210)
    above := canvas_add_card(&board, 360, -200)
    canvas_connect(&board, middle, right, .RIGHT, .LEFT)
    canvas_connect(&board, left, middle, .RIGHT, .LEFT)
    canvas_connect(&board, above, middle, .BOTTOM, .TOP)

    board.selected = left
    canvas_keyboard_key(&board, &ed, .E, {}, screen)
    testing.expect_value(t, board.selected_edge, 2)
    canvas_keyboard_key(&board, &ed, .L, {}, screen)
    testing.expect_value(t, board.selected, middle)
    canvas_keyboard_key(&board, &ed, .E, {}, screen)
    testing.expect_value(t, board.selected_edge, 1)
    canvas_keyboard_key(&board, &ed, .B, {}, screen)
    testing.expect_value(t, board.selected, middle)
    canvas_keyboard_key(&board, &ed, .K, {}, screen)
    testing.expect_value(t, board.selected_edge, 3)
    canvas_keyboard_key(&board, &ed, .UP, {}, screen)
    testing.expect_value(t, board.selected, above)
    canvas_keyboard_key(&board, &ed, .J, {}, screen)
    testing.expect_value(t, board.selected_edge, 3)
    canvas_keyboard_key(&board, &ed, .DOWN, {}, screen)
    testing.expect_value(t, board.selected, middle)
    canvas_keyboard_key(&board, &ed, .H, {}, screen)
    testing.expect_value(t, board.selected_edge, 2)
    testing.expect_value(t, board.key_mode, Canvas_Key_Mode.NORMAL)
    canvas_keyboard_key(&board, &ed, .ENTER, {}, screen)
    testing.expect_value(t, board.editing_edge, 2)

    data := Theme_Data{line_spacing = 1.35}
    theme := Theme{data = &data}
    theme.fonts[.BODY].baseSize = 20
    field := canvas_label_editor_rect(&board, &ed, &theme, screen)
    edge := canvas_items(&board, "edges")[1].(json.Object)
    path, _ := canvas_edge_path(&board, canvas_items(&board, "nodes"), edge)
    testing.expect_value(t, canvas_center(field), canvas_path_midpoint(path))

    editor_begin_frame(&ed)
    editor_handle_charpress(&ed, 'a')
    editor_handle_charpress(&ed, 'é')
    editor_handle_keypress(&ed, .LEFT, {})
    editor_handle_charpress(&ed, 'b')
    editor_end_frame(&ed)
    canvas_finish_editing(&board, &ed)
    testing.expect_value(t, canvas_string(edge, "label"), "abé")
    canvas_keyboard_key(&board, &ed, .ENTER, {}, screen)
    editor_begin_frame(&ed)
    editor_handle_charpress(&ed, 'x')
    editor_handle_keypress(&ed, .ESCAPE, {})
    editor_handle_keypress(&ed, .U, {})
    editor_end_frame(&ed)
    canvas_finish_editing(&board, &ed)
    testing.expect_value(t, canvas_string(edge, "label"), "abé")
}

@(test)
test_canvas_keyboard_resize_previews_and_undoes :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    screen := [2]f32{800, 450}
    board.selected = canvas_add_card(&board, 150, 150)
    node := canvas_items(&board, "nodes")[0].(json.Object)
    undo_count := len(board.undo)
    canvas_keyboard_key(&board, &ed, .R, {}, screen)
    canvas_keyboard_key(&board, &ed, .L, {}, screen)
    canvas_keyboard_key(&board, &ed, .K, {}, screen)
    testing.expect_value(t, canvas_rect(&board, node), rl.Rectangle{150, 150, 270, 130})
    testing.expect_value(t, canvas_coord(node, "width"), f32(252))
    canvas_keyboard_key(&board, &ed, .ESCAPE, {}, screen)
    testing.expect_value(t, canvas_rect(&board, node), rl.Rectangle{150, 150, CANVAS_CARD_W, CANVAS_CARD_H})
    testing.expect_value(t, len(board.undo), undo_count)

    canvas_keyboard_key(&board, &ed, .R, {}, screen)
    canvas_keyboard_key(&board, &ed, .H, {}, screen)
    canvas_keyboard_key(&board, &ed, .J, {}, screen)
    canvas_keyboard_key(&board, &ed, .ENTER, {}, screen)
    testing.expect_value(t, canvas_node_rect(node), rl.Rectangle{150, 150, 242, 158})
    testing.expect_value(t, len(board.undo), undo_count + 1)
    canvas_keyboard_key(&board, &ed, .U, {}, screen)
    testing.expect_value(t, canvas_node_rect(node), rl.Rectangle{150, 150, CANVAS_CARD_W, CANVAS_CARD_H})
}

@(test)
test_canvas_mouse_move_snaps_off_grid_card_to_visible_grid :: proc(t: ^testing.T) {
    rect := rl.Rectangle{-17, 31, 252, 140}
    testing.expect_value(t, canvas_drag_move_position(rect, {-13, 10}, 1), [2]json.Integer{-28, 28})
    testing.expect_value(t, canvas_drag_move_position(rect, {-13, 10}, 0.5), [2]json.Integer{-56, 56})
}

@(test)
test_canvas_mouse_resize_snaps_to_grid_at_current_zoom :: proc(t: ^testing.T) {
    rect := rl.Rectangle{-17, 31, 252, 140}
    testing.expect_value(t, canvas_drag_resize_size(rect, {8, 20}, 0.5), [2]json.Integer{241, 137})
    testing.expect_value(t, canvas_drag_resize_size(rect, {-500, -500}, 0.5), [2]json.Integer{129, 81})
}

@(test)
test_canvas_keyboard_zoom_is_scoped_to_board :: proc(t: ^testing.T) {
    board := Canvas{zoom = 1}
    screen := [2]f32{800, 450}
    testing.expect(t, canvas_keyboard_zoom(&board, {.EQUAL}, {.CTRL}, screen, 1))
    testing.expect_value(t, board.zoom, f32(1.15))
    testing.expect_value(t, board.zoom_settle_at, f64(1 + CANVAS_ZOOM_SETTLE_SECONDS))

    board.editing = 1
    testing.expect(t, canvas_keyboard_zoom(&board, {.MINUS}, {.CTRL}, screen, 2))
    testing.expect(t, board.zoom < 1.15)
    board.expanded = true
    previous := board.zoom
    testing.expect(t, !canvas_keyboard_zoom(&board, {.EQUAL}, {.CTRL}, screen, 3))
    testing.expect_value(t, board.zoom, previous)
    when ODIN_OS == .Darwin {
        board.expanded = false
        testing.expect_value(t, canvas_zoom_key_delta(&board, .EQUAL, {.CMD}), 1)
        testing.expect_value(t, canvas_zoom_key_delta(&board, .MINUS, {.CMD}), -1)
    }
}

@(test)
test_canvas_move_snaps_to_the_visible_grid :: proc(t: ^testing.T) {
    board: Canvas
    canvas_init(&board)
    defer canvas_destroy(&board)
    ed: Editor
    screen := [2]f32{800, 450}
    board.zoom = 0.25
    board.selected = canvas_add_card(&board, -17, 31)
    step := canvas_grid_step(board.zoom)
    testing.expect_value(t, step, i64(112))
    testing.expect_value(t, canvas_grid_step(1), i64(28))

    canvas_keyboard_key(&board, &ed, .M, {}, screen)
    canvas_keyboard_key(&board, &ed, .H, {}, screen)
    testing.expect_value(t, board.key_move.values, [2]json.Integer{-112, 31})
    canvas_keyboard_key(&board, &ed, .H, {}, screen)
    testing.expect_value(t, board.key_move.values, [2]json.Integer{-224, 31})
    canvas_keyboard_key(&board, &ed, .K, {}, screen)
    testing.expect_value(t, board.key_move.values, [2]json.Integer{-224, 0})
    canvas_keyboard_key(&board, &ed, .L, {}, screen)
    testing.expect_value(t, board.key_move.values, [2]json.Integer{-112, 0})
    canvas_keyboard_key(&board, &ed, .J, {}, screen)
    testing.expect_value(t, board.key_move.values, [2]json.Integer{-112, 112})
    canvas_keyboard_key(&board, &ed, .ENTER, {}, screen)
    node := canvas_items(&board, "nodes")[0].(json.Object)
    testing.expect_value(t, canvas_node_rect(node), rl.Rectangle{-112, 112, 224, 112})
}

@(test)
test_canvas_repeat_uses_distinct_movement_and_zoom_intervals :: proc(t: ^testing.T) {
    keys: Key_Repeat_State
    keys.keys[.H] = {is_pressed = true, pressed_at = 10, repeat_time = 10}
    keys.keys[.EQUAL] = {is_pressed = true, pressed_at = 10, repeat_time = 10}
    testing.expect(t, !key_repeat_should_repeat(&keys, .H, 10.20, CANVAS_REPEAT_DELAY_MS, CANVAS_DIRECTION_REPEAT_MS))
    testing.expect(t, !key_repeat_should_repeat(&keys, .EQUAL, 10.20, CANVAS_REPEAT_DELAY_MS, CANVAS_ZOOM_REPEAT_MS))
    testing.expect(t, key_repeat_should_repeat(&keys, .H, 10.22, CANVAS_REPEAT_DELAY_MS, CANVAS_DIRECTION_REPEAT_MS))
    testing.expect(t, key_repeat_should_repeat(&keys, .EQUAL, 10.22, CANVAS_REPEAT_DELAY_MS, CANVAS_ZOOM_REPEAT_MS))
    testing.expect(t, key_repeat_should_repeat(&keys, .H, 10.27, CANVAS_REPEAT_DELAY_MS, CANVAS_DIRECTION_REPEAT_MS))
    testing.expect(t, !key_repeat_should_repeat(&keys, .EQUAL, 10.27, CANVAS_REPEAT_DELAY_MS, CANVAS_ZOOM_REPEAT_MS))
    testing.expect(t, key_repeat_should_repeat(&keys, .EQUAL, 10.31, CANVAS_REPEAT_DELAY_MS, CANVAS_ZOOM_REPEAT_MS))
    keys.keys[.EQUAL].is_pressed = false
    testing.expect(t, !key_repeat_should_repeat(&keys, .EQUAL, 10.50, CANVAS_REPEAT_DELAY_MS, CANVAS_ZOOM_REPEAT_MS))
}
