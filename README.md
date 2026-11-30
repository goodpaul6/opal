# Opal Notebook

A native alternative to Obsidian. Only has the features I care about.

Use `:theme` to toggle between dark and light, or choose one with `:theme dark` or `:theme light`. The command works in the canvas and the Markdown editor.

Ctrl+[ works anywhere Esc does.

## Canvas

Launch Opal to start a blank board, or pass a `.canvas` filename to reopen one.

- Double-click empty space to create a Markdown card. You can also press `n` or use **New card**. The new card stays selected on the canvas. Press `i` to start writing.
- Select one or more cards and click **Color** to pick a tint. With the keyboard, open `:col` (short for `:color`), move with `j`/`k` or the arrow keys, and press Enter. Choose **Default** to clear the tint.
- Drag a card to move it along the visible grid, or drag its bottom-right handle to resize it. When dragging a selection, the card you grab snaps and the others keep their relative positions. To connect cards, drag from a side handle and release near the side you want on the destination card.
- Double-click an arrow or select it and press Enter to edit its label in place with the same editor as a card. Enter adds a line break. Press Cmd/Ctrl+Enter or click outside to finish. An empty label removes it.
- Drag empty space to pan. Scroll or hold Cmd/Ctrl+Plus or Minus to zoom the board. Press `f` to center the selection at the current zoom, or Shift+F to fit the whole board. Select a card or arrow and press Delete to remove it. On the board, Cmd/Ctrl+Z undoes a change and Cmd/Ctrl+Shift+Z redoes it.
- Card text, padding, and arrow labels scale with board zoom. Wrapping stays the same. Opal reuses glyphs while you scroll and sharpens the text at the new zoom when scrolling stops. The expanded editor uses the regular writing font size.
- Double-click a card or select it and press Enter to edit Markdown in place with Opal's Vim bindings. With a card selected or open, press Cmd/Ctrl+Shift+Enter for a full-page editor. Press the shortcut again or choose **Collapse** to return to the same card in place. Click outside an inline editor, choose **Done**, press Cmd/Ctrl+Enter, or use `:q` to finish editing. The card stores its text inside the canvas file.
- **Save** or Cmd/Ctrl+S saves the whole board from either view. On the canvas, press `:` to enter commands such as `:w`, `:w "path.canvas"`, `:wq`, and `:q` in the bottom status line.
- **Open**, Cmd/Ctrl+O, or `:e "path.canvas"` opens a board. If the current board has unsaved edits, Enter saves them, `d` discards them, and Esc cancels. Use `:e! "path.canvas"` to open directly and discard unsaved edits.

Boards use [JSON Canvas 1.0](https://jsoncanvas.org/spec/1.0/). Pass a Markdown filename to Opal for the standalone editor, or launch with `--markdown` for a blank note.

### Keyboard canvas

- Use `h`/`j`/`k`/`l` or the arrow keys to select cards by direction. Use `b` to go left and `e` to go right. Hold Shift with the directional keys to pan. Press `i` to create a grid-aligned first card on an empty board or start writing in the selection. Press Enter to open the selected card in Normal mode. From the editor's Normal mode, Esc returns to the board.
- Press `gh`, `gj`, `gk`, or `gl` to create a card to the left, below, above, or to the right. The new card becomes the selection, so you can chain these commands before pressing `i` to write. `a`, `o`, and `O` also create a card to the right, below, or above.
- Press `m` and use `h`/`j`/`k`/`l` to move a card one visible grid line at a time. Enter places it and Esc cancels.
- Press `r` to resize a card. Use `h`/`l` to narrow or widen it and `k`/`j` to shorten or lengthen it one grid line at a time. Enter applies the size and Esc cancels.
- Press `gc`, navigate with `h`/`j`/`k`/`l`, and press Enter to connect to an existing card. Press `gcc` followed by `h`/`j`/`k`/`l` to create a connected card in that direction. While connecting, hold Shift with the directional keys to choose the destination side, or hold Option/Alt to choose the source side.
- The same directional keys move between cards and arrows. Press Enter on a highlighted arrow to edit its label. Tab also works as a shortcut to a nearby arrow.
- Press `yy` on a card, then `p` to paste a copy beside the current selection. Opal tries right, below, left, and above. If all four adjacent spots are occupied, it uses the nearest open spot in those lanes.
- Press `d` or `x` to remove the selected card or arrow, `u` to undo, or Ctrl+R to redo.

### Groups

- Highlight a card and press `v`. Extend the selection with the directional keys, then press Enter to wrap it in a group. Press `g b` to wrap just the highlighted item, or to create an empty group when nothing is selected.
- Shift-click to add a card to the selection. Cmd-click on macOS or Ctrl-click elsewhere toggles a card. Press Enter to create a group, or drag any selected card onto an existing group to add the whole selection.
- Press `i` on a group to edit its title in place. Press `g p` from a card or nested group to select its parent. With a group selected, `a`, `o`, and `O` add a card inside it.
- Press `m` to move a group and its contents together or `r` to resize its frame. The frame cannot shrink past its contents. Press `d` to remove the frame and keep its contents.
- Hold Shift and drag from empty space to add a region to the selection, then press Enter to box it. Drag a group's header to move it. A destination group highlights as you drag over it and expands around the items you drop.

Titles use the JSON Canvas group `label` field. Opal stores nesting in `opalParent` and reads nesting from box geometry when importing groups without that field.

## Writing Markdown

In Normal mode, `c` followed by a motion replaces the motion's range and enters Insert mode. Use `cw` to change the rest of a word without consuming the following space, `ce` through the word end, `cc` for the current line, or `C` for the rest of the line. Use `c` in Visual mode to replace the selection. Undo reverts the deletion and replacement together.

In insert mode, press Enter at the end of a list item to continue it. Numbered lists increment and task lists start a fresh unchecked item. Press Enter on an empty item to leave the list, or Shift+Enter to insert a plain newline.

In insert mode and at the command prompt, Ctrl+W deletes the previous word. Alt+Left/Right or Alt+B/F move by word, and Alt+Backspace/Delete delete backward/forward by word. On macOS, use Option as Alt. Ctrl+A/Ctrl+E and Home/End move to the start/end of the line.

On macOS, Cmd+Backspace deletes to the start of the line and Cmd+Forward Delete deletes to the end. Cmd+Left/Right move to the start/end of the line, and Cmd+Up/Down move to the start/end of the document. In the command prompt, these use the ends of the prompt text.

In Normal mode, press `u` to undo and Ctrl+R to redo.

Press `yy` in Normal mode to copy the current line to the system clipboard. Press Shift+V to select whole lines, extend the selection with `j`/`k` or ↑/↓, then press `y` to copy or `d` to cut. In Normal mode, `p` pastes after the caret or line and Shift+P pastes before it. In Visual mode, `p` replaces the selection. Ctrl/Cmd+C copies the selection, and Ctrl/Cmd+V pastes in Normal, Visual, or Insert mode.

Press `v` in Normal mode to select characters. Extend the selection with arrows, `h`/`j`/`k`/`l`, or word motions such as `w`, `b`, and `e`. Dragging in the note enters the same mode. Use `y`, `d`, or `p` as usual.

## Rendering checks

Opal uses raylib. Capture a fixed-size PNG using the same editor renderer as the interactive window:

```sh
odin run . -thread-count:1 -- --screenshot fixtures/markdown-rendering.md /tmp/opal-markdown.png
```

Pass any Markdown file in place of the fixture. Append `--density 2` for a 1600×900 Retina reference with the same logical layout and native 2× glyphs. To exercise fractional and higher framebuffer scales, `--density` accepts 1 through 3 in quarter steps (for example, `--density 1.5` produces 1200×675). Use `--command 'w draft.md'` to capture the command line without executing it. Capture mode uses a hidden window and still needs a graphical session.

### Typing and zoom timings

```sh
odin run . -thread-count:1 -o:speed -define:OPAL_TRACE_INPUT=true
```

The trace writes one line to stderr per frame with input, including key repeats. It reports input handling, caret layout, page layout and drawing, status drawing, and raylib presentation and event polling. The total starts when Opal begins processing the frame. Idle Opal waits for events without submitting stationary frames. A separate line records atlas and metrics preparation whenever a font size is built. The first use of a style can include an atlas build, and the previous zoom level retains its atlases for quick toggling.

### Startup timings

Build once and run the binary with `--benchmark-startup` to time startup without including compilation. It opens a normal window and exits after presenting the first frame. The output breaks out platform window setup, font preparation, first draw, and presentation/event polling.

```sh
odin build . -thread-count:1 -o:speed
./opal --benchmark-startup
```

After changing the bundled Inter font or its atlas codepoints, regenerate its macOS kerning table with:

```sh
odin test . -thread-count:1 -define:OPAL_GENERATE_FONT_PAIRS=true -define:ODIN_TEST_NAMES=main.generate_inter_font_pairs
```

### Text edge contrast

On macOS, Opal strengthens partial glyph coverage when it builds the font atlas. The adjustment gives light text on dark backgrounds more edge contrast and preserves transparent pixels, solid ink, and glyph placement. To compare with the previous rendering, disable the adjustment and capture the same fixture.

```sh
odin run . -thread-count:1 -define:OPAL_TEXT_COVERAGE=false -- --screenshot fixtures/markdown-rendering.md /tmp/opal-coverage-off.png --density 2
```

## TODO

- [x] Add central theme struct
- [x] Add status bar and display current mode
- [x] Add the ability to zoom in and out (with crisp fonts)
- [x] Add command input
- [x] Add `dw` action + motion from Vim
- [x] Add support for undo
- [x] Refactor undo code to be less clown
- [x] Add support for scrolling
- [x] Add support for redo
- [x] Add line wrapping
- [x] Factor our modifier keys into bit_field
- [x] Allow adjusting the bounds of the text display
- [x] Add margin to left and right side when rendering
- [x] Break long individual tokens when wrapping
- [x] Add command parser
- [x] Add support for saving and loading
- [x] Add support for `gg` and `G`
- [x] Add support for `r`
- [x] Add support for `{` and `}` movements
- [x] Modify `wrapped_lines` to be a display data structure instead
- [x] Scroll cursor into view
- [x] Parse text into useful nodes before display gen
- [ ] Switch to GLFW + NanoVG instead
- [ ] Parse using `vendor:commonmark` instead
- [ ] Correctly highlight markdown TODO lists
- [ ] Add ability to flash status for a period of time
- [ ] Add tab completion to commands
- [ ] Refactor undo commit calls to always happen unless a bool is set
- [ ] Add vim end-of-line/start-of-line jk nav behavior
- [ ] Add support for repeat (`.`), very tricky just record keyboard lol
- [ ] Show workspace tree when doing `:E`
- [ ] Add command for new day file
- [ ] Add forward and backward search bindings
- [ ] Add support for copy/paste of text
- [ ] Add support for copy/paste of images
- [ ] Add command to push the current document to `opalnotebook.com`
- [ ] Detect conflicts document push similar to how Git's `--force-with-lease` works
- [ ] Create server for live collaborative editing (maybe using GGPO lol)?

## BUGS

- [ ] When there's a linewrap and a pre right after the wrap, it seems to swap modes
- [ ] Little bug in Odin compiler where it list  `-build-mode:lib` twice in help
- [ ] I can transmute a `^[2]int` to `^[]byte` but I think that's incorrect since `^[2]int` doesn't have the same memory layout as a slice
