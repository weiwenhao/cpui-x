mod render

import allocator as ac

// skrifa 0.50's outline/autohint/topo/mod.rs: the segments and edges of an
// outline along one axis. Indices are -1 for None.

// TopoFlags.
pub const AH_TOPO_ROUND = 1
pub const AH_TOPO_SERIF = 2
pub const AH_TOPO_DONE = 4
pub const AH_TOPO_NEUTRAL = 8

pub type ah_segment_t = struct {
    int flags
    int dir
    int pos
    int delta
    int min_coord
    int max_coord
    int height
    int score
    int len
    int link_ix
    int serif_ix
    int first_ix
    int last_ix
    int edge_ix
    int edge_next_ix
}

pub type ah_edge_t = struct {
    int fpos
    int opos
    int pos
    int flags
    int dir
    bool has_blue
    ah_scaled_width_t blue_edge
    int link_ix
    int serif_ix
    int scale
    int first_ix
    int last_ix
}

pub type ah_axis_t = struct {
    int dim
    int major_dir
    vec<ah_segment_t> segments
    vec<ah_edge_t> edges
}

pub fn ah_axis_new():ah_axis_t {
    return ah_axis_t{segments: vec<ah_segment_t>.alloc(&ac.heap, ah_segment_t{}, 0), edges: vec<ah_edge_t>.alloc(&ac.heap, ah_edge_t{}, 0)}
}

pub fn ah_axis_t.release(*self) {
    self.segments.deinit()
    self.edges.deinit()
}

// i16 as Rust casts to it.
pub fn ah_i16(int v):int { return ((v + 32768) & 0xFFFF) - 32768 }

pub fn ah_segment_new():ah_segment_t {
    return ah_segment_t{dir: AH_DIR_NONE, link_ix: -1, serif_ix: -1, edge_ix: -1, edge_next_ix: -1}
}

pub fn ah_edge_new():ah_edge_t {
    return ah_edge_t{dir: AH_DIR_NONE, link_ix: -1, serif_ix: -1}
}

// Axis::reset.
pub fn ah_axis_t.reset(*self, int dim, int orientation) {
    self.dim = dim
    if dim == AH_DIM_HORIZONTAL {
        if orientation == AH_ORIENT_CW { self.major_dir = AH_DIR_DOWN } else { self.major_dir = AH_DIR_UP }
    } else {
        if orientation == AH_ORIENT_CW { self.major_dir = AH_DIR_RIGHT } else { self.major_dir = AH_DIR_LEFT }
    }
    frame_vec_truncate_ot(&self.segments, 0)
    frame_vec_truncate_ot(&self.edges, 0)
}

// Axis::insert_edge: kept sorted by original position.
pub fn ah_axis_t.insert_edge(*self, ah_edge_t edge, bool top_to_bottom_hinting) {
    self.edges.push(edge)
    var edges = self.edges
    if edges.len() == 1 { return }
    var ix = edges.len() - 1
    for ix > 0 {
        var prev_ix = ix - 1
        var prev_fpos = edges[prev_ix].fpos
        if (top_to_bottom_hinting && prev_fpos > edge.fpos) || (!top_to_bottom_hinting && prev_fpos < edge.fpos) { break }
        if prev_fpos == edge.fpos && edge.dir == self.major_dir { break }
        edges[ix] = edges[prev_ix]
        ix -= 1
    }
    edges[ix] = edge
}

// Axis::append_segment_to_edge.
pub fn ah_axis_t.append_segment_to_edge(*self, int segment_ix, int edge_ix) {
    var edges = self.edges
    var segments = self.segments
    var first_ix = edges[edge_ix].first_ix
    var last_ix = edges[edge_ix].last_ix
    edges[edge_ix].last_ix = segment_ix
    segments[segment_ix].edge_next_ix = first_ix
    segments[last_ix].edge_next_ix = segment_ix
}
