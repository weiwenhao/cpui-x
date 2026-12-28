mod render

// Port of draw/canvas.rs Scratch, the buffers a Renderer keeps for its frames (frame.rs
// Frame::scratch), as far as Frame::stroke_rounded, Frame::raster and the gradient ramp use them:
// `vector` (vector.rs VectorScratch) and `ramp`. They are reused from call to call, so drawing
// a path or a gradient again allocates nothing once they are large enough.
pub type frame_scratch_t = struct {
    bool ready
    vector_scratch_t vector
    // frame.rs Frame::ramp's color tables (render/gradient.x ramp_of).
    bool has_ramps
    vec<gradient_kept_t> ramps
    int ramp_turn
    // Scratch::corners: the corner squares Frame::within_rounded saves (render/frame_rounded.x).
    bool has_corners
    vec<u32> corners
    // Scratch::points and Scratch::cover: Frame::polygon's scaled points and coverage row.
    bool has_polygon
    vec<f32> points
    vec<f32> cover
    // Scratch::layer: what Frame::blend scales a capture in (render/layer.x).
    layer_buffers_t layer
}

// The scratch of frames made with frame_new, which have no renderer.
frame_scratch_t g_frame_scratch = frame_scratch_t{}

// The frame's scratch: its renderer's, else the one frame_new frames share. Its buffers are made
// on first use.
pub fn frame_t.scratch_of(*self):ptr<frame_scratch_t> {
    var sc = self.scratch
    if sc == null { sc = &g_frame_scratch }
    if !sc.ready {
        sc.vector = vector_scratch_new()
        sc.ready = true
    }
    return sc
}

// Renderer::release_scratch's part for Scratch::default(): frees what frames grew, made again on
// first use.
pub fn frame_scratch_t.release(*self):void {
    if self.ready {
        var v = &self.vector
        v.mask.deinit()
        v.piece.deinit()
        v.verbs.deinit()
        v.points.deinit()
        v.dashes.deinit()
        v.dot_verbs.deinit()
        v.dot_points.deinit()
        v.device.verbs.deinit()
        v.device.points.deinit()
        v.outline.verbs.deinit()
        v.outline.points.deinit()
        v.stroke.segments.deinit()
        v.stroke.group.deinit()
        v.stroke.splits.deinit()
        v.stroke.curves.deinit()
        v.raster.free()
        var lane = 0
        for lane < v.lanes.len() {
            v.lanes[lane].free()
            lane += 1
        }
        v.lanes.deinit()
    }
    if self.has_ramps { self.ramps.deinit() }
    self.corners.deinit()
    self.points.deinit()
    self.cover.deinit()
    var l = &self.layer
    l.x0s.deinit()
    l.x1s.deinit()
    l.xw.deinit()
    l.y0s.deinit()
    l.y1s.deinit()
    l.yw.deinit()
    l.blended.deinit()
    l.before.deinit()
    l.after.deinit()
    *self = frame_scratch_t{}
}
