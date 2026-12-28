mod quartz_core
import objc
import objc.core_foundation
import objc.core_graphics
import objc.foundation
import objc.foundation.{ns_value_t}

// Written by tools/gen.py from the headers of QuartzCore. Do not edit.

const LIBRARY = '/System/Library/Frameworks/QuartzCore.framework/QuartzCore'

// --- types

pub type ca_layer_t = anyptr
pub type ca_transform3d_t = struct {
    f64 m11
    f64 m12
    f64 m13
    f64 m14
    f64 m21
    f64 m22
    f64 m23
    f64 m24
    f64 m31
    f64 m32
    f64 m33
    f64 m34
    f64 m41
    f64 m42
    f64 m43
    f64 m44
}
pub type ca_edge_antialiasing_mask_t = u32
pub type ca_corner_mask_t = uint
pub type ca_autoresizing_mask_t = u32
pub type ca_animation_t = anyptr
pub type ca_media_timing_function_t = anyptr
pub type ca_frame_rate_range_t = struct {
    f32 minimum
    f32 maximum
    f32 preferred
}
pub type ca_property_animation_t = anyptr
pub type ca_value_function_t = anyptr
pub type ca_basic_animation_t = anyptr
pub type ca_keyframe_animation_t = anyptr
pub type ca_spring_animation_t = anyptr
pub type ca_transition_t = anyptr
pub type ca_animation_group_t = anyptr
pub type ca_constraint_layout_manager_t = anyptr
pub type ca_constraint_t = anyptr
pub type ca_constraint_attribute_t = i32
pub type ca_display_link_t = anyptr
pub type caedr_metadata_t = anyptr
pub type ca_metal_layer_t = anyptr
pub type ca_metal_display_link_update_t = anyptr
pub type ca_metal_display_link_t = anyptr
pub type ca_emitter_cell_t = anyptr
pub type ca_emitter_layer_t = anyptr
pub type ca_gradient_layer_t = anyptr
pub type ca_remote_layer_client_t = anyptr
pub type ca_remote_layer_server_t = anyptr
pub type ca_renderer_t = anyptr
pub type ca_replicator_layer_t = anyptr
pub type ca_scroll_layer_t = anyptr
pub type ca_shape_layer_t = anyptr
pub type ca_text_layer_t = anyptr
pub type ca_tiled_layer_t = anyptr
pub type ca_transaction_t = anyptr
pub type ca_transform_layer_t = anyptr
pub type ca_media_timing_t = anyptr
pub type ca_layout_manager_t = anyptr
pub type ca_action_t = anyptr
pub type ca_layer_delegate_t = anyptr
pub type ca_animation_delegate_t = anyptr
pub type ca_metal_drawable_t = anyptr
pub type ca_metal_display_link_delegate_t = anyptr

// --- constants

pub const CA_LAYER_NOT_SIZABLE = 0
pub const CA_LAYER_MIN_X_MARGIN = 1
pub const CA_LAYER_WIDTH_SIZABLE = 2
pub const CA_LAYER_MAX_X_MARGIN = 4
pub const CA_LAYER_MIN_Y_MARGIN = 8
pub const CA_LAYER_HEIGHT_SIZABLE = 16
pub const CA_LAYER_MAX_Y_MARGIN = 32
pub const CA_LAYER_LEFT_EDGE = 1
pub const CA_LAYER_RIGHT_EDGE = 2
pub const CA_LAYER_BOTTOM_EDGE = 4
pub const CA_LAYER_TOP_EDGE = 8
pub const CA_LAYER_MIN_X_MIN_Y_CORNER = 1
pub const CA_LAYER_MAX_X_MIN_Y_CORNER = 2
pub const CA_LAYER_MIN_X_MAX_Y_CORNER = 4
pub const CA_LAYER_MAX_X_MAX_Y_CORNER = 8
pub const CA_CONSTRAINT_MIN_X = 0
pub const CA_CONSTRAINT_MID_X = 1
pub const CA_CONSTRAINT_MAX_X = 2
pub const CA_CONSTRAINT_WIDTH = 3
pub const CA_CONSTRAINT_MIN_Y = 4
pub const CA_CONSTRAINT_MID_Y = 5
pub const CA_CONSTRAINT_MAX_Y = 6
pub const CA_CONSTRAINT_HEIGHT = 7

// --- selectors, once each was used

objc.sel_t s_alloc = null
objc.sel_t s_new = null
objc.sel_t s_init = null
objc.sel_t s_bounds = null
objc.sel_t s_setBounds_ = null
objc.sel_t s_position = null
objc.sel_t s_setPosition_ = null
objc.sel_t s_zPosition = null
objc.sel_t s_setZPosition_ = null
objc.sel_t s_anchorPoint = null
objc.sel_t s_setAnchorPoint_ = null
objc.sel_t s_anchorPointZ = null
objc.sel_t s_setAnchorPointZ_ = null
objc.sel_t s_transform = null
objc.sel_t s_setTransform_ = null
objc.sel_t s_frame = null
objc.sel_t s_setFrame_ = null
objc.sel_t s_isHidden = null
objc.sel_t s_setHidden_ = null
objc.sel_t s_isDoubleSided = null
objc.sel_t s_setDoubleSided_ = null
objc.sel_t s_isGeometryFlipped = null
objc.sel_t s_setGeometryFlipped_ = null
objc.sel_t s_superlayer = null
objc.sel_t s_sublayers = null
objc.sel_t s_setSublayers_ = null
objc.sel_t s_sublayerTransform = null
objc.sel_t s_setSublayerTransform_ = null
objc.sel_t s_mask = null
objc.sel_t s_setMask_ = null
objc.sel_t s_masksToBounds = null
objc.sel_t s_setMasksToBounds_ = null
objc.sel_t s_contents = null
objc.sel_t s_setContents_ = null
objc.sel_t s_contentsRect = null
objc.sel_t s_setContentsRect_ = null
objc.sel_t s_contentsGravity = null
objc.sel_t s_setContentsGravity_ = null
objc.sel_t s_contentsScale = null
objc.sel_t s_setContentsScale_ = null
objc.sel_t s_contentsCenter = null
objc.sel_t s_setContentsCenter_ = null
objc.sel_t s_contentsFormat = null
objc.sel_t s_setContentsFormat_ = null
objc.sel_t s_wantsExtendedDynamicRangeContent = null
objc.sel_t s_setWantsExtendedDynamicRangeContent_ = null
objc.sel_t s_toneMapMode = null
objc.sel_t s_setToneMapMode_ = null
objc.sel_t s_preferredDynamicRange = null
objc.sel_t s_setPreferredDynamicRange_ = null
objc.sel_t s_contentsHeadroom = null
objc.sel_t s_setContentsHeadroom_ = null
objc.sel_t s_minificationFilter = null
objc.sel_t s_setMinificationFilter_ = null
objc.sel_t s_magnificationFilter = null
objc.sel_t s_setMagnificationFilter_ = null
objc.sel_t s_minificationFilterBias = null
objc.sel_t s_setMinificationFilterBias_ = null
objc.sel_t s_isOpaque = null
objc.sel_t s_setOpaque_ = null
objc.sel_t s_needsDisplayOnBoundsChange = null
objc.sel_t s_setNeedsDisplayOnBoundsChange_ = null
objc.sel_t s_drawsAsynchronously = null
objc.sel_t s_setDrawsAsynchronously_ = null
objc.sel_t s_edgeAntialiasingMask = null
objc.sel_t s_setEdgeAntialiasingMask_ = null
objc.sel_t s_allowsEdgeAntialiasing = null
objc.sel_t s_setAllowsEdgeAntialiasing_ = null
objc.sel_t s_backgroundColor = null
objc.sel_t s_setBackgroundColor_ = null
objc.sel_t s_cornerRadius = null
objc.sel_t s_setCornerRadius_ = null
objc.sel_t s_maskedCorners = null
objc.sel_t s_setMaskedCorners_ = null
objc.sel_t s_cornerCurve = null
objc.sel_t s_setCornerCurve_ = null
objc.sel_t s_borderWidth = null
objc.sel_t s_setBorderWidth_ = null
objc.sel_t s_borderColor = null
objc.sel_t s_setBorderColor_ = null
objc.sel_t s_opacity = null
objc.sel_t s_setOpacity_ = null
objc.sel_t s_allowsGroupOpacity = null
objc.sel_t s_setAllowsGroupOpacity_ = null
objc.sel_t s_compositingFilter = null
objc.sel_t s_setCompositingFilter_ = null
objc.sel_t s_filters = null
objc.sel_t s_setFilters_ = null
objc.sel_t s_backgroundFilters = null
objc.sel_t s_setBackgroundFilters_ = null
objc.sel_t s_shouldRasterize = null
objc.sel_t s_setShouldRasterize_ = null
objc.sel_t s_rasterizationScale = null
objc.sel_t s_setRasterizationScale_ = null
objc.sel_t s_shadowColor = null
objc.sel_t s_setShadowColor_ = null
objc.sel_t s_shadowOpacity = null
objc.sel_t s_setShadowOpacity_ = null
objc.sel_t s_shadowOffset = null
objc.sel_t s_setShadowOffset_ = null
objc.sel_t s_shadowRadius = null
objc.sel_t s_setShadowRadius_ = null
objc.sel_t s_shadowPath = null
objc.sel_t s_setShadowPath_ = null
objc.sel_t s_autoresizingMask = null
objc.sel_t s_setAutoresizingMask_ = null
objc.sel_t s_layoutManager = null
objc.sel_t s_setLayoutManager_ = null
objc.sel_t s_actions = null
objc.sel_t s_setActions_ = null
objc.sel_t s_name = null
objc.sel_t s_setName_ = null
objc.sel_t s_delegate = null
objc.sel_t s_setDelegate_ = null
objc.sel_t s_style = null
objc.sel_t s_setStyle_ = null
objc.sel_t s_layer = null
objc.sel_t s_initWithLayer_ = null
objc.sel_t s_presentationLayer = null
objc.sel_t s_modelLayer = null
objc.sel_t s_defaultValueForKey_ = null
objc.sel_t s_needsDisplayForKey_ = null
objc.sel_t s_shouldArchiveValueForKey_ = null
objc.sel_t s_affineTransform = null
objc.sel_t s_setAffineTransform_ = null
objc.sel_t s_contentsAreFlipped = null
objc.sel_t s_removeFromSuperlayer = null
objc.sel_t s_addSublayer_ = null
objc.sel_t s_insertSublayer_atIndex_ = null
objc.sel_t s_insertSublayer_below_ = null
objc.sel_t s_insertSublayer_above_ = null
objc.sel_t s_replaceSublayer_with_ = null
objc.sel_t s_convertPoint_fromLayer_ = null
objc.sel_t s_convertPoint_toLayer_ = null
objc.sel_t s_convertRect_fromLayer_ = null
objc.sel_t s_convertRect_toLayer_ = null
objc.sel_t s_convertTime_fromLayer_ = null
objc.sel_t s_convertTime_toLayer_ = null
objc.sel_t s_hitTest_ = null
objc.sel_t s_containsPoint_ = null
objc.sel_t s_display = null
objc.sel_t s_setNeedsDisplay = null
objc.sel_t s_setNeedsDisplayInRect_ = null
objc.sel_t s_needsDisplay = null
objc.sel_t s_displayIfNeeded = null
objc.sel_t s_drawInContext_ = null
objc.sel_t s_renderInContext_ = null
objc.sel_t s_cornerCurveExpansionFactor_ = null
objc.sel_t s_preferredFrameSize = null
objc.sel_t s_setNeedsLayout = null
objc.sel_t s_needsLayout = null
objc.sel_t s_layoutIfNeeded = null
objc.sel_t s_layoutSublayers = null
objc.sel_t s_resizeSublayersWithOldSize_ = null
objc.sel_t s_resizeWithOldSuperlayerSize_ = null
objc.sel_t s_defaultActionForKey_ = null
objc.sel_t s_actionForKey_ = null
objc.sel_t s_addAnimation_forKey_ = null
objc.sel_t s_removeAllAnimations = null
objc.sel_t s_removeAnimationForKey_ = null
objc.sel_t s_animationKeys = null
objc.sel_t s_animationForKey_ = null
objc.sel_t s_timingFunction = null
objc.sel_t s_setTimingFunction_ = null
objc.sel_t s_isRemovedOnCompletion = null
objc.sel_t s_setRemovedOnCompletion_ = null
objc.sel_t s_preferredFrameRateRange = null
objc.sel_t s_setPreferredFrameRateRange_ = null
objc.sel_t s_animation = null
objc.sel_t s_keyPath = null
objc.sel_t s_setKeyPath_ = null
objc.sel_t s_isAdditive = null
objc.sel_t s_setAdditive_ = null
objc.sel_t s_isCumulative = null
objc.sel_t s_setCumulative_ = null
objc.sel_t s_valueFunction = null
objc.sel_t s_setValueFunction_ = null
objc.sel_t s_animationWithKeyPath_ = null
objc.sel_t s_fromValue = null
objc.sel_t s_setFromValue_ = null
objc.sel_t s_toValue = null
objc.sel_t s_setToValue_ = null
objc.sel_t s_byValue = null
objc.sel_t s_setByValue_ = null
objc.sel_t s_values = null
objc.sel_t s_setValues_ = null
objc.sel_t s_path = null
objc.sel_t s_setPath_ = null
objc.sel_t s_keyTimes = null
objc.sel_t s_setKeyTimes_ = null
objc.sel_t s_timingFunctions = null
objc.sel_t s_setTimingFunctions_ = null
objc.sel_t s_calculationMode = null
objc.sel_t s_setCalculationMode_ = null
objc.sel_t s_tensionValues = null
objc.sel_t s_setTensionValues_ = null
objc.sel_t s_continuityValues = null
objc.sel_t s_setContinuityValues_ = null
objc.sel_t s_biasValues = null
objc.sel_t s_setBiasValues_ = null
objc.sel_t s_rotationMode = null
objc.sel_t s_setRotationMode_ = null
objc.sel_t s_mass = null
objc.sel_t s_setMass_ = null
objc.sel_t s_stiffness = null
objc.sel_t s_setStiffness_ = null
objc.sel_t s_damping = null
objc.sel_t s_setDamping_ = null
objc.sel_t s_initialVelocity = null
objc.sel_t s_setInitialVelocity_ = null
objc.sel_t s_allowsOverdamping = null
objc.sel_t s_setAllowsOverdamping_ = null
objc.sel_t s_settlingDuration = null
objc.sel_t s_perceptualDuration = null
objc.sel_t s_bounce = null
objc.sel_t s_initWithPerceptualDuration_bounce_ = null
objc.sel_t s_type = null
objc.sel_t s_setType_ = null
objc.sel_t s_subtype = null
objc.sel_t s_setSubtype_ = null
objc.sel_t s_startProgress = null
objc.sel_t s_setStartProgress_ = null
objc.sel_t s_endProgress = null
objc.sel_t s_setEndProgress_ = null
objc.sel_t s_filter = null
objc.sel_t s_setFilter_ = null
objc.sel_t s_animations = null
objc.sel_t s_setAnimations_ = null
objc.sel_t s_attribute = null
objc.sel_t s_sourceName = null
objc.sel_t s_sourceAttribute = null
objc.sel_t s_scale = null
objc.sel_t s_offset = null
objc.sel_t s_constraintWithAttribute_relativeTo_attribute_scale_offset_ = null
objc.sel_t s_constraintWithAttribute_relativeTo_attribute_offset_ = null
objc.sel_t s_constraintWithAttribute_relativeTo_attribute_ = null
objc.sel_t s_initWithAttribute_relativeTo_attribute_scale_offset_ = null
objc.sel_t s_timestamp = null
objc.sel_t s_duration = null
objc.sel_t s_targetTimestamp = null
objc.sel_t s_isPaused = null
objc.sel_t s_setPaused_ = null
objc.sel_t s_addToRunLoop_forMode_ = null
objc.sel_t s_removeFromRunLoop_forMode_ = null
objc.sel_t s_invalidate = null
objc.sel_t s_HLGMetadata = null
objc.sel_t s_isAvailable = null
objc.sel_t s_HDR10MetadataWithDisplayInfo_contentInfo_opticalOutputScale_ = null
objc.sel_t s_HDR10MetadataWithMinLuminance_maxLuminance_opticalOutputScale_ = null
objc.sel_t s_HLGMetadataWithAmbientViewingEnvironment_ = null
objc.sel_t s_device = null
objc.sel_t s_setDevice_ = null
objc.sel_t s_preferredDevice = null
objc.sel_t s_pixelFormat = null
objc.sel_t s_setPixelFormat_ = null
objc.sel_t s_framebufferOnly = null
objc.sel_t s_setFramebufferOnly_ = null
objc.sel_t s_drawableSize = null
objc.sel_t s_setDrawableSize_ = null
objc.sel_t s_maximumDrawableCount = null
objc.sel_t s_setMaximumDrawableCount_ = null
objc.sel_t s_presentsWithTransaction = null
objc.sel_t s_setPresentsWithTransaction_ = null
objc.sel_t s_colorspace = null
objc.sel_t s_setColorspace_ = null
objc.sel_t s_EDRMetadata = null
objc.sel_t s_setEDRMetadata_ = null
objc.sel_t s_displaySyncEnabled = null
objc.sel_t s_setDisplaySyncEnabled_ = null
objc.sel_t s_allowsNextDrawableTimeout = null
objc.sel_t s_setAllowsNextDrawableTimeout_ = null
objc.sel_t s_developerHUDProperties = null
objc.sel_t s_setDeveloperHUDProperties_ = null
objc.sel_t s_residencySet = null
objc.sel_t s_nextDrawable = null
objc.sel_t s_drawable = null
objc.sel_t s_targetPresentationTimestamp = null
objc.sel_t s_preferredFrameLatency = null
objc.sel_t s_setPreferredFrameLatency_ = null
objc.sel_t s_initWithMetalLayer_ = null
objc.sel_t s_isEnabled = null
objc.sel_t s_setEnabled_ = null
objc.sel_t s_birthRate = null
objc.sel_t s_setBirthRate_ = null
objc.sel_t s_lifetime = null
objc.sel_t s_setLifetime_ = null
objc.sel_t s_lifetimeRange = null
objc.sel_t s_setLifetimeRange_ = null
objc.sel_t s_emissionLatitude = null
objc.sel_t s_setEmissionLatitude_ = null
objc.sel_t s_emissionLongitude = null
objc.sel_t s_setEmissionLongitude_ = null
objc.sel_t s_emissionRange = null
objc.sel_t s_setEmissionRange_ = null
objc.sel_t s_velocity = null
objc.sel_t s_setVelocity_ = null
objc.sel_t s_velocityRange = null
objc.sel_t s_setVelocityRange_ = null
objc.sel_t s_xAcceleration = null
objc.sel_t s_setXAcceleration_ = null
objc.sel_t s_yAcceleration = null
objc.sel_t s_setYAcceleration_ = null
objc.sel_t s_zAcceleration = null
objc.sel_t s_setZAcceleration_ = null
objc.sel_t s_setScale_ = null
objc.sel_t s_scaleRange = null
objc.sel_t s_setScaleRange_ = null
objc.sel_t s_scaleSpeed = null
objc.sel_t s_setScaleSpeed_ = null
objc.sel_t s_spin = null
objc.sel_t s_setSpin_ = null
objc.sel_t s_spinRange = null
objc.sel_t s_setSpinRange_ = null
objc.sel_t s_color = null
objc.sel_t s_setColor_ = null
objc.sel_t s_redRange = null
objc.sel_t s_setRedRange_ = null
objc.sel_t s_greenRange = null
objc.sel_t s_setGreenRange_ = null
objc.sel_t s_blueRange = null
objc.sel_t s_setBlueRange_ = null
objc.sel_t s_alphaRange = null
objc.sel_t s_setAlphaRange_ = null
objc.sel_t s_redSpeed = null
objc.sel_t s_setRedSpeed_ = null
objc.sel_t s_greenSpeed = null
objc.sel_t s_setGreenSpeed_ = null
objc.sel_t s_blueSpeed = null
objc.sel_t s_setBlueSpeed_ = null
objc.sel_t s_alphaSpeed = null
objc.sel_t s_setAlphaSpeed_ = null
objc.sel_t s_emitterCells = null
objc.sel_t s_setEmitterCells_ = null
objc.sel_t s_emitterCell = null
objc.sel_t s_emitterPosition = null
objc.sel_t s_setEmitterPosition_ = null
objc.sel_t s_emitterZPosition = null
objc.sel_t s_setEmitterZPosition_ = null
objc.sel_t s_emitterSize = null
objc.sel_t s_setEmitterSize_ = null
objc.sel_t s_emitterDepth = null
objc.sel_t s_setEmitterDepth_ = null
objc.sel_t s_emitterShape = null
objc.sel_t s_setEmitterShape_ = null
objc.sel_t s_emitterMode = null
objc.sel_t s_setEmitterMode_ = null
objc.sel_t s_renderMode = null
objc.sel_t s_setRenderMode_ = null
objc.sel_t s_preservesDepth = null
objc.sel_t s_setPreservesDepth_ = null
objc.sel_t s_seed = null
objc.sel_t s_setSeed_ = null
objc.sel_t s_functionWithName_ = null
objc.sel_t s_functionWithControlPoints____ = null
objc.sel_t s_initWithControlPoints____ = null
objc.sel_t s_getControlPointAtIndex_values_ = null
objc.sel_t s_colors = null
objc.sel_t s_setColors_ = null
objc.sel_t s_locations = null
objc.sel_t s_setLocations_ = null
objc.sel_t s_startPoint = null
objc.sel_t s_setStartPoint_ = null
objc.sel_t s_endPoint = null
objc.sel_t s_setEndPoint_ = null
objc.sel_t s_clientId = null
objc.sel_t s_setLayer_ = null
objc.sel_t s_initWithServerPort_ = null
objc.sel_t s_serverPort = null
objc.sel_t s_sharedServer = null
objc.sel_t s_rendererWithMTLTexture_options_ = null
objc.sel_t s_beginFrameAtTime_timeStamp_ = null
objc.sel_t s_updateBounds = null
objc.sel_t s_addUpdateRect_ = null
objc.sel_t s_render = null
objc.sel_t s_nextFrameTime = null
objc.sel_t s_endFrame = null
objc.sel_t s_setDestination_ = null
objc.sel_t s_instanceCount = null
objc.sel_t s_setInstanceCount_ = null
objc.sel_t s_instanceDelay = null
objc.sel_t s_setInstanceDelay_ = null
objc.sel_t s_instanceTransform = null
objc.sel_t s_setInstanceTransform_ = null
objc.sel_t s_instanceColor = null
objc.sel_t s_setInstanceColor_ = null
objc.sel_t s_instanceRedOffset = null
objc.sel_t s_setInstanceRedOffset_ = null
objc.sel_t s_instanceGreenOffset = null
objc.sel_t s_setInstanceGreenOffset_ = null
objc.sel_t s_instanceBlueOffset = null
objc.sel_t s_setInstanceBlueOffset_ = null
objc.sel_t s_instanceAlphaOffset = null
objc.sel_t s_setInstanceAlphaOffset_ = null
objc.sel_t s_scrollMode = null
objc.sel_t s_setScrollMode_ = null
objc.sel_t s_scrollToPoint_ = null
objc.sel_t s_scrollToRect_ = null
objc.sel_t s_fillColor = null
objc.sel_t s_setFillColor_ = null
objc.sel_t s_fillRule = null
objc.sel_t s_setFillRule_ = null
objc.sel_t s_strokeColor = null
objc.sel_t s_setStrokeColor_ = null
objc.sel_t s_strokeStart = null
objc.sel_t s_setStrokeStart_ = null
objc.sel_t s_strokeEnd = null
objc.sel_t s_setStrokeEnd_ = null
objc.sel_t s_lineWidth = null
objc.sel_t s_setLineWidth_ = null
objc.sel_t s_miterLimit = null
objc.sel_t s_setMiterLimit_ = null
objc.sel_t s_lineCap = null
objc.sel_t s_setLineCap_ = null
objc.sel_t s_lineJoin = null
objc.sel_t s_setLineJoin_ = null
objc.sel_t s_lineDashPhase = null
objc.sel_t s_setLineDashPhase_ = null
objc.sel_t s_lineDashPattern = null
objc.sel_t s_setLineDashPattern_ = null
objc.sel_t s_string = null
objc.sel_t s_setString_ = null
objc.sel_t s_font = null
objc.sel_t s_setFont_ = null
objc.sel_t s_fontSize = null
objc.sel_t s_setFontSize_ = null
objc.sel_t s_foregroundColor = null
objc.sel_t s_setForegroundColor_ = null
objc.sel_t s_isWrapped = null
objc.sel_t s_setWrapped_ = null
objc.sel_t s_truncationMode = null
objc.sel_t s_setTruncationMode_ = null
objc.sel_t s_alignmentMode = null
objc.sel_t s_setAlignmentMode_ = null
objc.sel_t s_allowsFontSubpixelQuantization = null
objc.sel_t s_setAllowsFontSubpixelQuantization_ = null
objc.sel_t s_levelsOfDetail = null
objc.sel_t s_setLevelsOfDetail_ = null
objc.sel_t s_levelsOfDetailBias = null
objc.sel_t s_setLevelsOfDetailBias_ = null
objc.sel_t s_tileSize = null
objc.sel_t s_setTileSize_ = null
objc.sel_t s_fadeDuration = null
objc.sel_t s_begin = null
objc.sel_t s_commit = null
objc.sel_t s_flush = null
objc.sel_t s_lock = null
objc.sel_t s_unlock = null
objc.sel_t s_animationDuration = null
objc.sel_t s_setAnimationDuration_ = null
objc.sel_t s_animationTimingFunction = null
objc.sel_t s_setAnimationTimingFunction_ = null
objc.sel_t s_disableActions = null
objc.sel_t s_setDisableActions_ = null
objc.sel_t s_completionBlock = null
objc.sel_t s_setCompletionBlock_ = null
objc.sel_t s_valueForKey_ = null
objc.sel_t s_setValue_forKey_ = null
objc.sel_t s_CATransform3DValue = null
objc.sel_t s_valueWithCATransform3D_ = null
objc.sel_t s_constraints = null
objc.sel_t s_setConstraints_ = null
objc.sel_t s_addConstraint_ = null
objc.sel_t s_layerWithRemoteClientId_ = null
objc.sel_t s_visibleRect = null
objc.sel_t s_scrollPoint_ = null
objc.sel_t s_scrollRectToVisible_ = null
objc.sel_t s_beginTime = null
objc.sel_t s_setBeginTime_ = null
objc.sel_t s_setDuration_ = null
objc.sel_t s_speed = null
objc.sel_t s_setSpeed_ = null
objc.sel_t s_timeOffset = null
objc.sel_t s_setTimeOffset_ = null
objc.sel_t s_repeatCount = null
objc.sel_t s_setRepeatCount_ = null
objc.sel_t s_repeatDuration = null
objc.sel_t s_setRepeatDuration_ = null
objc.sel_t s_autoreverses = null
objc.sel_t s_setAutoreverses_ = null
objc.sel_t s_fillMode = null
objc.sel_t s_setFillMode_ = null
objc.sel_t s_preferredSizeOfLayer_ = null
objc.sel_t s_invalidateLayoutOfLayer_ = null
objc.sel_t s_layoutSublayersOfLayer_ = null
objc.sel_t s_runActionForKey_object_arguments_ = null
objc.sel_t s_displayLayer_ = null
objc.sel_t s_drawLayer_inContext_ = null
objc.sel_t s_layerWillDraw_ = null
objc.sel_t s_actionForLayer_forKey_ = null
objc.sel_t s_animationDidStart_ = null
objc.sel_t s_animationDidStop_finished_ = null
objc.sel_t s_texture = null
objc.sel_t s_metalDisplayLink_needsUpdate_ = null

// --- classes, protocols and functions

// CALayer
anyptr c_ca_layer_t = null

pub fn ca_layer_t.class():anyptr { return objc.cached_class(&c_ca_layer_t, LIBRARY, 'CALayer') }

pub fn ca_layer_t.alloc():ca_layer_t {
    return objc.msg0<ca_layer_t>(ca_layer_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_layer_t.new():ca_layer_t {
    return objc.msg0<ca_layer_t>(ca_layer_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_layer_t.init(self):ca_layer_t {
    return objc.msg0<ca_layer_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_layer_t.bounds(self):objc.rect_t {
    return objc.msg0<objc.rect_t>(self as anyptr, objc.cached_sel(&s_bounds, 'bounds'))
}

pub fn ca_layer_t.set_bounds(self, objc.rect_t bounds) {
    objc.msg1<void, objc.rect_t>(self as anyptr, objc.cached_sel(&s_setBounds_, 'setBounds:'), bounds)
}

pub fn ca_layer_t.position(self):objc.point_t {
    return objc.msg0<objc.point_t>(self as anyptr, objc.cached_sel(&s_position, 'position'))
}

pub fn ca_layer_t.set_position(self, objc.point_t position) {
    objc.msg1<void, objc.point_t>(self as anyptr, objc.cached_sel(&s_setPosition_, 'setPosition:'), position)
}

pub fn ca_layer_t.z_position(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_zPosition, 'zPosition'))
}

pub fn ca_layer_t.set_z_position(self, f64 z_position) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setZPosition_, 'setZPosition:'), z_position)
}

pub fn ca_layer_t.anchor_point(self):objc.point_t {
    return objc.msg0<objc.point_t>(self as anyptr, objc.cached_sel(&s_anchorPoint, 'anchorPoint'))
}

pub fn ca_layer_t.set_anchor_point(self, objc.point_t anchor_point) {
    objc.msg1<void, objc.point_t>(self as anyptr, objc.cached_sel(&s_setAnchorPoint_, 'setAnchorPoint:'), anchor_point)
}

pub fn ca_layer_t.anchor_point_z(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_anchorPointZ, 'anchorPointZ'))
}

pub fn ca_layer_t.set_anchor_point_z(self, f64 anchor_point_z) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setAnchorPointZ_, 'setAnchorPointZ:'), anchor_point_z)
}

pub fn ca_layer_t.transform(self):ca_transform3d_t {
    return objc.msg0<ca_transform3d_t>(self as anyptr, objc.cached_sel(&s_transform, 'transform'))
}

pub fn ca_layer_t.set_transform(self, ca_transform3d_t transform) {
    objc.msg1<void, ca_transform3d_t>(self as anyptr, objc.cached_sel(&s_setTransform_, 'setTransform:'), transform)
}

pub fn ca_layer_t.frame(self):objc.rect_t {
    return objc.msg0<objc.rect_t>(self as anyptr, objc.cached_sel(&s_frame, 'frame'))
}

pub fn ca_layer_t.set_frame(self, objc.rect_t frame) {
    objc.msg1<void, objc.rect_t>(self as anyptr, objc.cached_sel(&s_setFrame_, 'setFrame:'), frame)
}

pub fn ca_layer_t.is_hidden(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isHidden, 'isHidden'))
}

pub fn ca_layer_t.set_hidden(self, bool hidden) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setHidden_, 'setHidden:'), hidden)
}

pub fn ca_layer_t.is_double_sided(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isDoubleSided, 'isDoubleSided'))
}

pub fn ca_layer_t.set_double_sided(self, bool double_sided) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setDoubleSided_, 'setDoubleSided:'), double_sided)
}

pub fn ca_layer_t.is_geometry_flipped(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isGeometryFlipped, 'isGeometryFlipped'))
}

pub fn ca_layer_t.set_geometry_flipped(self, bool geometry_flipped) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setGeometryFlipped_, 'setGeometryFlipped:'), geometry_flipped)
}

pub fn ca_layer_t.superlayer(self):ca_layer_t {
    return objc.msg0<ca_layer_t>(self as anyptr, objc.cached_sel(&s_superlayer, 'superlayer'))
}

pub fn ca_layer_t.sublayers(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_sublayers, 'sublayers'))
}

pub fn ca_layer_t.set_sublayers(self, foundation.ns_array_t sublayers) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setSublayers_, 'setSublayers:'), sublayers)
}

pub fn ca_layer_t.sublayer_transform(self):ca_transform3d_t {
    return objc.msg0<ca_transform3d_t>(self as anyptr, objc.cached_sel(&s_sublayerTransform, 'sublayerTransform'))
}

pub fn ca_layer_t.set_sublayer_transform(self, ca_transform3d_t sublayer_transform) {
    objc.msg1<void, ca_transform3d_t>(self as anyptr, objc.cached_sel(&s_setSublayerTransform_, 'setSublayerTransform:'), sublayer_transform)
}

pub fn ca_layer_t.mask(self):ca_layer_t {
    return objc.msg0<ca_layer_t>(self as anyptr, objc.cached_sel(&s_mask, 'mask'))
}

pub fn ca_layer_t.set_mask(self, ca_layer_t mask) {
    objc.msg1<void, ca_layer_t>(self as anyptr, objc.cached_sel(&s_setMask_, 'setMask:'), mask)
}

pub fn ca_layer_t.masks_to_bounds(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_masksToBounds, 'masksToBounds'))
}

pub fn ca_layer_t.set_masks_to_bounds(self, bool masks_to_bounds) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setMasksToBounds_, 'setMasksToBounds:'), masks_to_bounds)
}

pub fn ca_layer_t.contents(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_contents, 'contents'))
}

pub fn ca_layer_t.set_contents(self, anyptr contents) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setContents_, 'setContents:'), contents)
}

pub fn ca_layer_t.contents_rect(self):objc.rect_t {
    return objc.msg0<objc.rect_t>(self as anyptr, objc.cached_sel(&s_contentsRect, 'contentsRect'))
}

pub fn ca_layer_t.set_contents_rect(self, objc.rect_t contents_rect) {
    objc.msg1<void, objc.rect_t>(self as anyptr, objc.cached_sel(&s_setContentsRect_, 'setContentsRect:'), contents_rect)
}

pub fn ca_layer_t.contents_gravity(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_contentsGravity, 'contentsGravity'))
}

pub fn ca_layer_t.set_contents_gravity(self, foundation.ns_string_t contents_gravity) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setContentsGravity_, 'setContentsGravity:'), contents_gravity)
}

pub fn ca_layer_t.contents_scale(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_contentsScale, 'contentsScale'))
}

pub fn ca_layer_t.set_contents_scale(self, f64 contents_scale) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setContentsScale_, 'setContentsScale:'), contents_scale)
}

pub fn ca_layer_t.contents_center(self):objc.rect_t {
    return objc.msg0<objc.rect_t>(self as anyptr, objc.cached_sel(&s_contentsCenter, 'contentsCenter'))
}

pub fn ca_layer_t.set_contents_center(self, objc.rect_t contents_center) {
    objc.msg1<void, objc.rect_t>(self as anyptr, objc.cached_sel(&s_setContentsCenter_, 'setContentsCenter:'), contents_center)
}

pub fn ca_layer_t.contents_format(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_contentsFormat, 'contentsFormat'))
}

pub fn ca_layer_t.set_contents_format(self, foundation.ns_string_t contents_format) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setContentsFormat_, 'setContentsFormat:'), contents_format)
}

pub fn ca_layer_t.wants_extended_dynamic_range_content(self):bool { // macOS 14
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_wantsExtendedDynamicRangeContent, 'wantsExtendedDynamicRangeContent'))
}

pub fn ca_layer_t.set_wants_extended_dynamic_range_content(self, bool wants_extended_dynamic_range_content) { // macOS 14
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setWantsExtendedDynamicRangeContent_, 'setWantsExtendedDynamicRangeContent:'), wants_extended_dynamic_range_content)
}

pub fn ca_layer_t.tone_map_mode(self):foundation.ns_string_t { // macOS 15
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_toneMapMode, 'toneMapMode'))
}

pub fn ca_layer_t.set_tone_map_mode(self, foundation.ns_string_t tone_map_mode) { // macOS 15
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setToneMapMode_, 'setToneMapMode:'), tone_map_mode)
}

pub fn ca_layer_t.preferred_dynamic_range(self):foundation.ns_string_t { // macOS 26
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_preferredDynamicRange, 'preferredDynamicRange'))
}

pub fn ca_layer_t.set_preferred_dynamic_range(self, foundation.ns_string_t preferred_dynamic_range) { // macOS 26
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setPreferredDynamicRange_, 'setPreferredDynamicRange:'), preferred_dynamic_range)
}

pub fn ca_layer_t.contents_headroom(self):f64 { // macOS 26
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_contentsHeadroom, 'contentsHeadroom'))
}

pub fn ca_layer_t.set_contents_headroom(self, f64 contents_headroom) { // macOS 26
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setContentsHeadroom_, 'setContentsHeadroom:'), contents_headroom)
}

pub fn ca_layer_t.minification_filter(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_minificationFilter, 'minificationFilter'))
}

pub fn ca_layer_t.set_minification_filter(self, foundation.ns_string_t minification_filter) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setMinificationFilter_, 'setMinificationFilter:'), minification_filter)
}

pub fn ca_layer_t.magnification_filter(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_magnificationFilter, 'magnificationFilter'))
}

pub fn ca_layer_t.set_magnification_filter(self, foundation.ns_string_t magnification_filter) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setMagnificationFilter_, 'setMagnificationFilter:'), magnification_filter)
}

pub fn ca_layer_t.minification_filter_bias(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_minificationFilterBias, 'minificationFilterBias'))
}

pub fn ca_layer_t.set_minification_filter_bias(self, f32 minification_filter_bias) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setMinificationFilterBias_, 'setMinificationFilterBias:'), minification_filter_bias)
}

pub fn ca_layer_t.is_opaque(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isOpaque, 'isOpaque'))
}

pub fn ca_layer_t.set_opaque(self, bool opaque) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setOpaque_, 'setOpaque:'), opaque)
}

pub fn ca_layer_t.needs_display_on_bounds_change(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_needsDisplayOnBoundsChange, 'needsDisplayOnBoundsChange'))
}

pub fn ca_layer_t.set_needs_display_on_bounds_change(self, bool needs_display_on_bounds_change) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setNeedsDisplayOnBoundsChange_, 'setNeedsDisplayOnBoundsChange:'), needs_display_on_bounds_change)
}

pub fn ca_layer_t.draws_asynchronously(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_drawsAsynchronously, 'drawsAsynchronously'))
}

pub fn ca_layer_t.set_draws_asynchronously(self, bool draws_asynchronously) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setDrawsAsynchronously_, 'setDrawsAsynchronously:'), draws_asynchronously)
}

pub fn ca_layer_t.edge_antialiasing_mask(self):ca_edge_antialiasing_mask_t {
    return objc.msg0<ca_edge_antialiasing_mask_t>(self as anyptr, objc.cached_sel(&s_edgeAntialiasingMask, 'edgeAntialiasingMask'))
}

pub fn ca_layer_t.set_edge_antialiasing_mask(self, ca_edge_antialiasing_mask_t edge_antialiasing_mask) {
    objc.msg1<void, ca_edge_antialiasing_mask_t>(self as anyptr, objc.cached_sel(&s_setEdgeAntialiasingMask_, 'setEdgeAntialiasingMask:'), edge_antialiasing_mask)
}

pub fn ca_layer_t.allows_edge_antialiasing(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_allowsEdgeAntialiasing, 'allowsEdgeAntialiasing'))
}

pub fn ca_layer_t.set_allows_edge_antialiasing(self, bool allows_edge_antialiasing) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setAllowsEdgeAntialiasing_, 'setAllowsEdgeAntialiasing:'), allows_edge_antialiasing)
}

pub fn ca_layer_t.background_color(self):core_graphics.cg_color_t {
    return objc.msg0<core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_backgroundColor, 'backgroundColor'))
}

pub fn ca_layer_t.set_background_color(self, core_graphics.cg_color_t background_color) {
    objc.msg1<void, core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_setBackgroundColor_, 'setBackgroundColor:'), background_color)
}

pub fn ca_layer_t.corner_radius(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_cornerRadius, 'cornerRadius'))
}

pub fn ca_layer_t.set_corner_radius(self, f64 corner_radius) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setCornerRadius_, 'setCornerRadius:'), corner_radius)
}

pub fn ca_layer_t.masked_corners(self):ca_corner_mask_t {
    return objc.msg0<ca_corner_mask_t>(self as anyptr, objc.cached_sel(&s_maskedCorners, 'maskedCorners'))
}

pub fn ca_layer_t.set_masked_corners(self, ca_corner_mask_t masked_corners) {
    objc.msg1<void, ca_corner_mask_t>(self as anyptr, objc.cached_sel(&s_setMaskedCorners_, 'setMaskedCorners:'), masked_corners)
}

pub fn ca_layer_t.corner_curve(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_cornerCurve, 'cornerCurve'))
}

pub fn ca_layer_t.set_corner_curve(self, foundation.ns_string_t corner_curve) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setCornerCurve_, 'setCornerCurve:'), corner_curve)
}

pub fn ca_layer_t.border_width(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_borderWidth, 'borderWidth'))
}

pub fn ca_layer_t.set_border_width(self, f64 border_width) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setBorderWidth_, 'setBorderWidth:'), border_width)
}

pub fn ca_layer_t.border_color(self):core_graphics.cg_color_t {
    return objc.msg0<core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_borderColor, 'borderColor'))
}

pub fn ca_layer_t.set_border_color(self, core_graphics.cg_color_t border_color) {
    objc.msg1<void, core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_setBorderColor_, 'setBorderColor:'), border_color)
}

pub fn ca_layer_t.opacity(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_opacity, 'opacity'))
}

pub fn ca_layer_t.set_opacity(self, f32 opacity) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setOpacity_, 'setOpacity:'), opacity)
}

pub fn ca_layer_t.allows_group_opacity(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_allowsGroupOpacity, 'allowsGroupOpacity'))
}

pub fn ca_layer_t.set_allows_group_opacity(self, bool allows_group_opacity) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setAllowsGroupOpacity_, 'setAllowsGroupOpacity:'), allows_group_opacity)
}

pub fn ca_layer_t.compositing_filter(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_compositingFilter, 'compositingFilter'))
}

pub fn ca_layer_t.set_compositing_filter(self, anyptr compositing_filter) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setCompositingFilter_, 'setCompositingFilter:'), compositing_filter)
}

pub fn ca_layer_t.filters(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_filters, 'filters'))
}

pub fn ca_layer_t.set_filters(self, foundation.ns_array_t filters) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setFilters_, 'setFilters:'), filters)
}

pub fn ca_layer_t.background_filters(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_backgroundFilters, 'backgroundFilters'))
}

pub fn ca_layer_t.set_background_filters(self, foundation.ns_array_t background_filters) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setBackgroundFilters_, 'setBackgroundFilters:'), background_filters)
}

pub fn ca_layer_t.should_rasterize(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_shouldRasterize, 'shouldRasterize'))
}

pub fn ca_layer_t.set_should_rasterize(self, bool should_rasterize) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setShouldRasterize_, 'setShouldRasterize:'), should_rasterize)
}

pub fn ca_layer_t.rasterization_scale(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_rasterizationScale, 'rasterizationScale'))
}

pub fn ca_layer_t.set_rasterization_scale(self, f64 rasterization_scale) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setRasterizationScale_, 'setRasterizationScale:'), rasterization_scale)
}

pub fn ca_layer_t.shadow_color(self):core_graphics.cg_color_t {
    return objc.msg0<core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_shadowColor, 'shadowColor'))
}

pub fn ca_layer_t.set_shadow_color(self, core_graphics.cg_color_t shadow_color) {
    objc.msg1<void, core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_setShadowColor_, 'setShadowColor:'), shadow_color)
}

pub fn ca_layer_t.shadow_opacity(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_shadowOpacity, 'shadowOpacity'))
}

pub fn ca_layer_t.set_shadow_opacity(self, f32 shadow_opacity) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setShadowOpacity_, 'setShadowOpacity:'), shadow_opacity)
}

pub fn ca_layer_t.shadow_offset(self):objc.size_t {
    return objc.msg0<objc.size_t>(self as anyptr, objc.cached_sel(&s_shadowOffset, 'shadowOffset'))
}

pub fn ca_layer_t.set_shadow_offset(self, objc.size_t shadow_offset) {
    objc.msg1<void, objc.size_t>(self as anyptr, objc.cached_sel(&s_setShadowOffset_, 'setShadowOffset:'), shadow_offset)
}

pub fn ca_layer_t.shadow_radius(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_shadowRadius, 'shadowRadius'))
}

pub fn ca_layer_t.set_shadow_radius(self, f64 shadow_radius) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setShadowRadius_, 'setShadowRadius:'), shadow_radius)
}

pub fn ca_layer_t.shadow_path(self):core_graphics.cg_path_t {
    return objc.msg0<core_graphics.cg_path_t>(self as anyptr, objc.cached_sel(&s_shadowPath, 'shadowPath'))
}

pub fn ca_layer_t.set_shadow_path(self, core_graphics.cg_path_t shadow_path) {
    objc.msg1<void, core_graphics.cg_path_t>(self as anyptr, objc.cached_sel(&s_setShadowPath_, 'setShadowPath:'), shadow_path)
}

pub fn ca_layer_t.autoresizing_mask(self):ca_autoresizing_mask_t {
    return objc.msg0<ca_autoresizing_mask_t>(self as anyptr, objc.cached_sel(&s_autoresizingMask, 'autoresizingMask'))
}

pub fn ca_layer_t.set_autoresizing_mask(self, ca_autoresizing_mask_t autoresizing_mask) {
    objc.msg1<void, ca_autoresizing_mask_t>(self as anyptr, objc.cached_sel(&s_setAutoresizingMask_, 'setAutoresizingMask:'), autoresizing_mask)
}

pub fn ca_layer_t.layout_manager(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_layoutManager, 'layoutManager'))
}

pub fn ca_layer_t.set_layout_manager(self, anyptr layout_manager) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setLayoutManager_, 'setLayoutManager:'), layout_manager)
}

pub fn ca_layer_t.actions(self):foundation.ns_dictionary_t {
    return objc.msg0<foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_actions, 'actions'))
}

pub fn ca_layer_t.set_actions(self, foundation.ns_dictionary_t actions) {
    objc.msg1<void, foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_setActions_, 'setActions:'), actions)
}

pub fn ca_layer_t.name(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_name, 'name'))
}

pub fn ca_layer_t.set_name(self, foundation.ns_string_t name) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setName_, 'setName:'), name)
}

pub fn ca_layer_t.delegate(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_delegate, 'delegate'))
}

pub fn ca_layer_t.set_delegate(self, anyptr delegate) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setDelegate_, 'setDelegate:'), delegate)
}

pub fn ca_layer_t.style(self):foundation.ns_dictionary_t {
    return objc.msg0<foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_style, 'style'))
}

pub fn ca_layer_t.set_style(self, foundation.ns_dictionary_t style) {
    objc.msg1<void, foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_setStyle_, 'setStyle:'), style)
}

pub fn ca_layer_t.layer():ca_layer_t {
    return objc.msg0<ca_layer_t>(ca_layer_t.class(), objc.cached_sel(&s_layer, 'layer'))
}

pub fn ca_layer_t.init_with_layer(self, anyptr layer):ca_layer_t {
    return objc.msg1<ca_layer_t, anyptr>(self as anyptr, objc.cached_sel(&s_initWithLayer_, 'initWithLayer:'), layer)
}

pub fn ca_layer_t.presentation_layer(self):ca_layer_t {
    return objc.msg0<ca_layer_t>(self as anyptr, objc.cached_sel(&s_presentationLayer, 'presentationLayer'))
}

pub fn ca_layer_t.model_layer(self):ca_layer_t {
    return objc.msg0<ca_layer_t>(self as anyptr, objc.cached_sel(&s_modelLayer, 'modelLayer'))
}

pub fn ca_layer_t.default_value_for_key(foundation.ns_string_t key):anyptr {
    return objc.msg1<anyptr, foundation.ns_string_t>(ca_layer_t.class(), objc.cached_sel(&s_defaultValueForKey_, 'defaultValueForKey:'), key)
}

pub fn ca_layer_t.needs_display_for_key(foundation.ns_string_t key):bool {
    return objc.msg1<bool, foundation.ns_string_t>(ca_layer_t.class(), objc.cached_sel(&s_needsDisplayForKey_, 'needsDisplayForKey:'), key)
}

pub fn ca_layer_t.should_archive_value_for_key(self, foundation.ns_string_t key):bool {
    return objc.msg1<bool, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_shouldArchiveValueForKey_, 'shouldArchiveValueForKey:'), key)
}

pub fn ca_layer_t.affine_transform(self):core_foundation.cg_affine_transform_t {
    return objc.msg0<core_foundation.cg_affine_transform_t>(self as anyptr, objc.cached_sel(&s_affineTransform, 'affineTransform'))
}

pub fn ca_layer_t.set_affine_transform(self, core_foundation.cg_affine_transform_t m) {
    objc.msg1<void, core_foundation.cg_affine_transform_t>(self as anyptr, objc.cached_sel(&s_setAffineTransform_, 'setAffineTransform:'), m)
}

pub fn ca_layer_t.contents_are_flipped(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_contentsAreFlipped, 'contentsAreFlipped'))
}

pub fn ca_layer_t.remove_from_superlayer(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_removeFromSuperlayer, 'removeFromSuperlayer'))
}

pub fn ca_layer_t.add_sublayer(self, ca_layer_t layer) {
    objc.msg1<void, ca_layer_t>(self as anyptr, objc.cached_sel(&s_addSublayer_, 'addSublayer:'), layer)
}

pub fn ca_layer_t.insert_sublayer_at_index(self, ca_layer_t layer, u32 idx) {
    objc.msg2<void, ca_layer_t, u32>(self as anyptr, objc.cached_sel(&s_insertSublayer_atIndex_, 'insertSublayer:atIndex:'), layer, idx)
}

pub fn ca_layer_t.insert_sublayer_below(self, ca_layer_t layer, ca_layer_t sibling) {
    objc.msg2<void, ca_layer_t, ca_layer_t>(self as anyptr, objc.cached_sel(&s_insertSublayer_below_, 'insertSublayer:below:'), layer, sibling)
}

pub fn ca_layer_t.insert_sublayer_above(self, ca_layer_t layer, ca_layer_t sibling) {
    objc.msg2<void, ca_layer_t, ca_layer_t>(self as anyptr, objc.cached_sel(&s_insertSublayer_above_, 'insertSublayer:above:'), layer, sibling)
}

pub fn ca_layer_t.replace_sublayer_with(self, ca_layer_t old_layer, ca_layer_t new_layer) {
    objc.msg2<void, ca_layer_t, ca_layer_t>(self as anyptr, objc.cached_sel(&s_replaceSublayer_with_, 'replaceSublayer:with:'), old_layer, new_layer)
}

pub fn ca_layer_t.convert_point_from_layer(self, objc.point_t p, ca_layer_t l):objc.point_t {
    return objc.msg2<objc.point_t, objc.point_t, ca_layer_t>(self as anyptr, objc.cached_sel(&s_convertPoint_fromLayer_, 'convertPoint:fromLayer:'), p, l)
}

pub fn ca_layer_t.convert_point_to_layer(self, objc.point_t p, ca_layer_t l):objc.point_t {
    return objc.msg2<objc.point_t, objc.point_t, ca_layer_t>(self as anyptr, objc.cached_sel(&s_convertPoint_toLayer_, 'convertPoint:toLayer:'), p, l)
}

pub fn ca_layer_t.convert_rect_from_layer(self, objc.rect_t r, ca_layer_t l):objc.rect_t {
    return objc.msg2<objc.rect_t, objc.rect_t, ca_layer_t>(self as anyptr, objc.cached_sel(&s_convertRect_fromLayer_, 'convertRect:fromLayer:'), r, l)
}

pub fn ca_layer_t.convert_rect_to_layer(self, objc.rect_t r, ca_layer_t l):objc.rect_t {
    return objc.msg2<objc.rect_t, objc.rect_t, ca_layer_t>(self as anyptr, objc.cached_sel(&s_convertRect_toLayer_, 'convertRect:toLayer:'), r, l)
}

pub fn ca_layer_t.convert_time_from_layer(self, f64 t, ca_layer_t l):f64 {
    return objc.msg2<f64, f64, ca_layer_t>(self as anyptr, objc.cached_sel(&s_convertTime_fromLayer_, 'convertTime:fromLayer:'), t, l)
}

pub fn ca_layer_t.convert_time_to_layer(self, f64 t, ca_layer_t l):f64 {
    return objc.msg2<f64, f64, ca_layer_t>(self as anyptr, objc.cached_sel(&s_convertTime_toLayer_, 'convertTime:toLayer:'), t, l)
}

pub fn ca_layer_t.hit_test(self, objc.point_t p):ca_layer_t {
    return objc.msg1<ca_layer_t, objc.point_t>(self as anyptr, objc.cached_sel(&s_hitTest_, 'hitTest:'), p)
}

pub fn ca_layer_t.contains_point(self, objc.point_t p):bool {
    return objc.msg1<bool, objc.point_t>(self as anyptr, objc.cached_sel(&s_containsPoint_, 'containsPoint:'), p)
}

pub fn ca_layer_t.display(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_display, 'display'))
}

pub fn ca_layer_t.set_needs_display(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_setNeedsDisplay, 'setNeedsDisplay'))
}

pub fn ca_layer_t.set_needs_display_in_rect(self, objc.rect_t r) {
    objc.msg1<void, objc.rect_t>(self as anyptr, objc.cached_sel(&s_setNeedsDisplayInRect_, 'setNeedsDisplayInRect:'), r)
}

pub fn ca_layer_t.needs_display(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_needsDisplay, 'needsDisplay'))
}

pub fn ca_layer_t.display_if_needed(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_displayIfNeeded, 'displayIfNeeded'))
}

pub fn ca_layer_t.draw_in_context(self, core_graphics.cg_context_t ctx) {
    objc.msg1<void, core_graphics.cg_context_t>(self as anyptr, objc.cached_sel(&s_drawInContext_, 'drawInContext:'), ctx)
}

pub fn ca_layer_t.render_in_context(self, core_graphics.cg_context_t ctx) {
    objc.msg1<void, core_graphics.cg_context_t>(self as anyptr, objc.cached_sel(&s_renderInContext_, 'renderInContext:'), ctx)
}

pub fn ca_layer_t.corner_curve_expansion_factor(foundation.ns_string_t curve):f64 {
    return objc.msg1<f64, foundation.ns_string_t>(ca_layer_t.class(), objc.cached_sel(&s_cornerCurveExpansionFactor_, 'cornerCurveExpansionFactor:'), curve)
}

pub fn ca_layer_t.preferred_frame_size(self):objc.size_t {
    return objc.msg0<objc.size_t>(self as anyptr, objc.cached_sel(&s_preferredFrameSize, 'preferredFrameSize'))
}

pub fn ca_layer_t.set_needs_layout(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_setNeedsLayout, 'setNeedsLayout'))
}

pub fn ca_layer_t.needs_layout(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_needsLayout, 'needsLayout'))
}

pub fn ca_layer_t.layout_if_needed(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_layoutIfNeeded, 'layoutIfNeeded'))
}

pub fn ca_layer_t.layout_sublayers(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_layoutSublayers, 'layoutSublayers'))
}

pub fn ca_layer_t.resize_sublayers_with_old_size(self, objc.size_t size) {
    objc.msg1<void, objc.size_t>(self as anyptr, objc.cached_sel(&s_resizeSublayersWithOldSize_, 'resizeSublayersWithOldSize:'), size)
}

pub fn ca_layer_t.resize_with_old_superlayer_size(self, objc.size_t size) {
    objc.msg1<void, objc.size_t>(self as anyptr, objc.cached_sel(&s_resizeWithOldSuperlayerSize_, 'resizeWithOldSuperlayerSize:'), size)
}

pub fn ca_layer_t.default_action_for_key(foundation.ns_string_t event):anyptr {
    return objc.msg1<anyptr, foundation.ns_string_t>(ca_layer_t.class(), objc.cached_sel(&s_defaultActionForKey_, 'defaultActionForKey:'), event)
}

pub fn ca_layer_t.action_for_key(self, foundation.ns_string_t event):anyptr {
    return objc.msg1<anyptr, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_actionForKey_, 'actionForKey:'), event)
}

pub fn ca_layer_t.add_animation_for_key(self, ca_animation_t anim, foundation.ns_string_t key) {
    objc.msg2<void, ca_animation_t, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_addAnimation_forKey_, 'addAnimation:forKey:'), anim, key)
}

pub fn ca_layer_t.remove_all_animations(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_removeAllAnimations, 'removeAllAnimations'))
}

pub fn ca_layer_t.remove_animation_for_key(self, foundation.ns_string_t key) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_removeAnimationForKey_, 'removeAnimationForKey:'), key)
}

pub fn ca_layer_t.animation_keys(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_animationKeys, 'animationKeys'))
}

pub fn ca_layer_t.animation_for_key(self, foundation.ns_string_t key):ca_animation_t {
    return objc.msg1<ca_animation_t, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_animationForKey_, 'animationForKey:'), key)
}

// CAAnimation
anyptr c_ca_animation_t = null

pub fn ca_animation_t.class():anyptr { return objc.cached_class(&c_ca_animation_t, LIBRARY, 'CAAnimation') }

pub fn ca_animation_t.alloc():ca_animation_t {
    return objc.msg0<ca_animation_t>(ca_animation_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_animation_t.new():ca_animation_t {
    return objc.msg0<ca_animation_t>(ca_animation_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_animation_t.init(self):ca_animation_t {
    return objc.msg0<ca_animation_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_animation_t.timing_function(self):ca_media_timing_function_t {
    return objc.msg0<ca_media_timing_function_t>(self as anyptr, objc.cached_sel(&s_timingFunction, 'timingFunction'))
}

pub fn ca_animation_t.set_timing_function(self, ca_media_timing_function_t timing_function) {
    objc.msg1<void, ca_media_timing_function_t>(self as anyptr, objc.cached_sel(&s_setTimingFunction_, 'setTimingFunction:'), timing_function)
}

pub fn ca_animation_t.delegate(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_delegate, 'delegate'))
}

pub fn ca_animation_t.set_delegate(self, anyptr delegate) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setDelegate_, 'setDelegate:'), delegate)
}

pub fn ca_animation_t.is_removed_on_completion(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isRemovedOnCompletion, 'isRemovedOnCompletion'))
}

pub fn ca_animation_t.set_removed_on_completion(self, bool removed_on_completion) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setRemovedOnCompletion_, 'setRemovedOnCompletion:'), removed_on_completion)
}

pub fn ca_animation_t.preferred_frame_rate_range(self):ca_frame_rate_range_t { // macOS 12
    return objc.msg0<ca_frame_rate_range_t>(self as anyptr, objc.cached_sel(&s_preferredFrameRateRange, 'preferredFrameRateRange'))
}

pub fn ca_animation_t.set_preferred_frame_rate_range(self, ca_frame_rate_range_t preferred_frame_rate_range) { // macOS 12
    objc.msg1<void, ca_frame_rate_range_t>(self as anyptr, objc.cached_sel(&s_setPreferredFrameRateRange_, 'setPreferredFrameRateRange:'), preferred_frame_rate_range)
}

pub fn ca_animation_t.animation():ca_animation_t {
    return objc.msg0<ca_animation_t>(ca_animation_t.class(), objc.cached_sel(&s_animation, 'animation'))
}

pub fn ca_animation_t.default_value_for_key(foundation.ns_string_t key):anyptr {
    return objc.msg1<anyptr, foundation.ns_string_t>(ca_animation_t.class(), objc.cached_sel(&s_defaultValueForKey_, 'defaultValueForKey:'), key)
}

pub fn ca_animation_t.should_archive_value_for_key(self, foundation.ns_string_t key):bool {
    return objc.msg1<bool, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_shouldArchiveValueForKey_, 'shouldArchiveValueForKey:'), key)
}

// CAPropertyAnimation
anyptr c_ca_property_animation_t = null

pub fn ca_property_animation_t.class():anyptr { return objc.cached_class(&c_ca_property_animation_t, LIBRARY, 'CAPropertyAnimation') }

pub fn ca_property_animation_t.alloc():ca_property_animation_t {
    return objc.msg0<ca_property_animation_t>(ca_property_animation_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_property_animation_t.new():ca_property_animation_t {
    return objc.msg0<ca_property_animation_t>(ca_property_animation_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_property_animation_t.init(self):ca_property_animation_t {
    return objc.msg0<ca_property_animation_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_property_animation_t.key_path(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_keyPath, 'keyPath'))
}

pub fn ca_property_animation_t.set_key_path(self, foundation.ns_string_t key_path) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setKeyPath_, 'setKeyPath:'), key_path)
}

pub fn ca_property_animation_t.is_additive(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isAdditive, 'isAdditive'))
}

pub fn ca_property_animation_t.set_additive(self, bool additive) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setAdditive_, 'setAdditive:'), additive)
}

pub fn ca_property_animation_t.is_cumulative(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isCumulative, 'isCumulative'))
}

pub fn ca_property_animation_t.set_cumulative(self, bool cumulative) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setCumulative_, 'setCumulative:'), cumulative)
}

pub fn ca_property_animation_t.value_function(self):ca_value_function_t {
    return objc.msg0<ca_value_function_t>(self as anyptr, objc.cached_sel(&s_valueFunction, 'valueFunction'))
}

pub fn ca_property_animation_t.set_value_function(self, ca_value_function_t value_function) {
    objc.msg1<void, ca_value_function_t>(self as anyptr, objc.cached_sel(&s_setValueFunction_, 'setValueFunction:'), value_function)
}

pub fn ca_property_animation_t.animation_with_key_path(foundation.ns_string_t path):ca_property_animation_t {
    return objc.msg1<ca_property_animation_t, foundation.ns_string_t>(ca_property_animation_t.class(), objc.cached_sel(&s_animationWithKeyPath_, 'animationWithKeyPath:'), path)
}

// CABasicAnimation
anyptr c_ca_basic_animation_t = null

pub fn ca_basic_animation_t.class():anyptr { return objc.cached_class(&c_ca_basic_animation_t, LIBRARY, 'CABasicAnimation') }

pub fn ca_basic_animation_t.alloc():ca_basic_animation_t {
    return objc.msg0<ca_basic_animation_t>(ca_basic_animation_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_basic_animation_t.new():ca_basic_animation_t {
    return objc.msg0<ca_basic_animation_t>(ca_basic_animation_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_basic_animation_t.init(self):ca_basic_animation_t {
    return objc.msg0<ca_basic_animation_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_basic_animation_t.from_value(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_fromValue, 'fromValue'))
}

pub fn ca_basic_animation_t.set_from_value(self, anyptr from_value) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setFromValue_, 'setFromValue:'), from_value)
}

pub fn ca_basic_animation_t.to_value(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_toValue, 'toValue'))
}

pub fn ca_basic_animation_t.set_to_value(self, anyptr to_value) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setToValue_, 'setToValue:'), to_value)
}

pub fn ca_basic_animation_t.by_value(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_byValue, 'byValue'))
}

pub fn ca_basic_animation_t.set_by_value(self, anyptr by_value) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setByValue_, 'setByValue:'), by_value)
}

// CAKeyframeAnimation
anyptr c_ca_keyframe_animation_t = null

pub fn ca_keyframe_animation_t.class():anyptr { return objc.cached_class(&c_ca_keyframe_animation_t, LIBRARY, 'CAKeyframeAnimation') }

pub fn ca_keyframe_animation_t.alloc():ca_keyframe_animation_t {
    return objc.msg0<ca_keyframe_animation_t>(ca_keyframe_animation_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_keyframe_animation_t.new():ca_keyframe_animation_t {
    return objc.msg0<ca_keyframe_animation_t>(ca_keyframe_animation_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_keyframe_animation_t.init(self):ca_keyframe_animation_t {
    return objc.msg0<ca_keyframe_animation_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_keyframe_animation_t.values(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_values, 'values'))
}

pub fn ca_keyframe_animation_t.set_values(self, foundation.ns_array_t values) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setValues_, 'setValues:'), values)
}

pub fn ca_keyframe_animation_t.path(self):core_graphics.cg_path_t {
    return objc.msg0<core_graphics.cg_path_t>(self as anyptr, objc.cached_sel(&s_path, 'path'))
}

pub fn ca_keyframe_animation_t.set_path(self, core_graphics.cg_path_t path) {
    objc.msg1<void, core_graphics.cg_path_t>(self as anyptr, objc.cached_sel(&s_setPath_, 'setPath:'), path)
}

pub fn ca_keyframe_animation_t.key_times(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_keyTimes, 'keyTimes'))
}

pub fn ca_keyframe_animation_t.set_key_times(self, foundation.ns_array_t key_times) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setKeyTimes_, 'setKeyTimes:'), key_times)
}

pub fn ca_keyframe_animation_t.timing_functions(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_timingFunctions, 'timingFunctions'))
}

pub fn ca_keyframe_animation_t.set_timing_functions(self, foundation.ns_array_t timing_functions) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setTimingFunctions_, 'setTimingFunctions:'), timing_functions)
}

pub fn ca_keyframe_animation_t.calculation_mode(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_calculationMode, 'calculationMode'))
}

pub fn ca_keyframe_animation_t.set_calculation_mode(self, foundation.ns_string_t calculation_mode) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setCalculationMode_, 'setCalculationMode:'), calculation_mode)
}

pub fn ca_keyframe_animation_t.tension_values(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_tensionValues, 'tensionValues'))
}

pub fn ca_keyframe_animation_t.set_tension_values(self, foundation.ns_array_t tension_values) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setTensionValues_, 'setTensionValues:'), tension_values)
}

pub fn ca_keyframe_animation_t.continuity_values(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_continuityValues, 'continuityValues'))
}

pub fn ca_keyframe_animation_t.set_continuity_values(self, foundation.ns_array_t continuity_values) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setContinuityValues_, 'setContinuityValues:'), continuity_values)
}

pub fn ca_keyframe_animation_t.bias_values(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_biasValues, 'biasValues'))
}

pub fn ca_keyframe_animation_t.set_bias_values(self, foundation.ns_array_t bias_values) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setBiasValues_, 'setBiasValues:'), bias_values)
}

pub fn ca_keyframe_animation_t.rotation_mode(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_rotationMode, 'rotationMode'))
}

pub fn ca_keyframe_animation_t.set_rotation_mode(self, foundation.ns_string_t rotation_mode) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setRotationMode_, 'setRotationMode:'), rotation_mode)
}

// CASpringAnimation
anyptr c_ca_spring_animation_t = null

pub fn ca_spring_animation_t.class():anyptr { return objc.cached_class(&c_ca_spring_animation_t, LIBRARY, 'CASpringAnimation') }

pub fn ca_spring_animation_t.alloc():ca_spring_animation_t {
    return objc.msg0<ca_spring_animation_t>(ca_spring_animation_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_spring_animation_t.new():ca_spring_animation_t {
    return objc.msg0<ca_spring_animation_t>(ca_spring_animation_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_spring_animation_t.init(self):ca_spring_animation_t {
    return objc.msg0<ca_spring_animation_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_spring_animation_t.mass(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_mass, 'mass'))
}

pub fn ca_spring_animation_t.set_mass(self, f64 mass) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setMass_, 'setMass:'), mass)
}

pub fn ca_spring_animation_t.stiffness(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_stiffness, 'stiffness'))
}

pub fn ca_spring_animation_t.set_stiffness(self, f64 stiffness) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setStiffness_, 'setStiffness:'), stiffness)
}

pub fn ca_spring_animation_t.damping(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_damping, 'damping'))
}

pub fn ca_spring_animation_t.set_damping(self, f64 damping) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setDamping_, 'setDamping:'), damping)
}

pub fn ca_spring_animation_t.initial_velocity(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_initialVelocity, 'initialVelocity'))
}

pub fn ca_spring_animation_t.set_initial_velocity(self, f64 initial_velocity) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setInitialVelocity_, 'setInitialVelocity:'), initial_velocity)
}

pub fn ca_spring_animation_t.allows_overdamping(self):bool { // macOS 14
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_allowsOverdamping, 'allowsOverdamping'))
}

pub fn ca_spring_animation_t.set_allows_overdamping(self, bool allows_overdamping) { // macOS 14
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setAllowsOverdamping_, 'setAllowsOverdamping:'), allows_overdamping)
}

pub fn ca_spring_animation_t.settling_duration(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_settlingDuration, 'settlingDuration'))
}

pub fn ca_spring_animation_t.perceptual_duration(self):f64 { // macOS 14
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_perceptualDuration, 'perceptualDuration'))
}

pub fn ca_spring_animation_t.bounce(self):f64 { // macOS 14
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_bounce, 'bounce'))
}

pub fn ca_spring_animation_t.init_with_perceptual_duration_bounce(self, f64 perceptual_duration, f64 bounce):ca_spring_animation_t { // macOS 14
    return objc.msg2<ca_spring_animation_t, f64, f64>(self as anyptr, objc.cached_sel(&s_initWithPerceptualDuration_bounce_, 'initWithPerceptualDuration:bounce:'), perceptual_duration, bounce)
}

// CATransition
anyptr c_ca_transition_t = null

pub fn ca_transition_t.class():anyptr { return objc.cached_class(&c_ca_transition_t, LIBRARY, 'CATransition') }

pub fn ca_transition_t.alloc():ca_transition_t {
    return objc.msg0<ca_transition_t>(ca_transition_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_transition_t.new():ca_transition_t {
    return objc.msg0<ca_transition_t>(ca_transition_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_transition_t.init(self):ca_transition_t {
    return objc.msg0<ca_transition_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_transition_t.type_(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_type, 'type'))
}

pub fn ca_transition_t.set_type(self, foundation.ns_string_t type_) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setType_, 'setType:'), type_)
}

pub fn ca_transition_t.subtype(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_subtype, 'subtype'))
}

pub fn ca_transition_t.set_subtype(self, foundation.ns_string_t subtype) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setSubtype_, 'setSubtype:'), subtype)
}

pub fn ca_transition_t.start_progress(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_startProgress, 'startProgress'))
}

pub fn ca_transition_t.set_start_progress(self, f32 start_progress) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setStartProgress_, 'setStartProgress:'), start_progress)
}

pub fn ca_transition_t.end_progress(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_endProgress, 'endProgress'))
}

pub fn ca_transition_t.set_end_progress(self, f32 end_progress) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setEndProgress_, 'setEndProgress:'), end_progress)
}

pub fn ca_transition_t.filter(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_filter, 'filter'))
}

pub fn ca_transition_t.set_filter(self, anyptr filter) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setFilter_, 'setFilter:'), filter)
}

// CAAnimationGroup
anyptr c_ca_animation_group_t = null

pub fn ca_animation_group_t.class():anyptr { return objc.cached_class(&c_ca_animation_group_t, LIBRARY, 'CAAnimationGroup') }

pub fn ca_animation_group_t.alloc():ca_animation_group_t {
    return objc.msg0<ca_animation_group_t>(ca_animation_group_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_animation_group_t.new():ca_animation_group_t {
    return objc.msg0<ca_animation_group_t>(ca_animation_group_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_animation_group_t.init(self):ca_animation_group_t {
    return objc.msg0<ca_animation_group_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_animation_group_t.animations(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_animations, 'animations'))
}

pub fn ca_animation_group_t.set_animations(self, foundation.ns_array_t animations) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setAnimations_, 'setAnimations:'), animations)
}

// CAConstraintLayoutManager
anyptr c_ca_constraint_layout_manager_t = null

pub fn ca_constraint_layout_manager_t.class():anyptr { return objc.cached_class(&c_ca_constraint_layout_manager_t, LIBRARY, 'CAConstraintLayoutManager') }

pub fn ca_constraint_layout_manager_t.alloc():ca_constraint_layout_manager_t {
    return objc.msg0<ca_constraint_layout_manager_t>(ca_constraint_layout_manager_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_constraint_layout_manager_t.new():ca_constraint_layout_manager_t {
    return objc.msg0<ca_constraint_layout_manager_t>(ca_constraint_layout_manager_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_constraint_layout_manager_t.init(self):ca_constraint_layout_manager_t {
    return objc.msg0<ca_constraint_layout_manager_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_constraint_layout_manager_t.layout_manager():ca_constraint_layout_manager_t {
    return objc.msg0<ca_constraint_layout_manager_t>(ca_constraint_layout_manager_t.class(), objc.cached_sel(&s_layoutManager, 'layoutManager'))
}

// CAConstraint
anyptr c_ca_constraint_t = null

pub fn ca_constraint_t.class():anyptr { return objc.cached_class(&c_ca_constraint_t, LIBRARY, 'CAConstraint') }

pub fn ca_constraint_t.alloc():ca_constraint_t {
    return objc.msg0<ca_constraint_t>(ca_constraint_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_constraint_t.new():ca_constraint_t {
    return objc.msg0<ca_constraint_t>(ca_constraint_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_constraint_t.init(self):ca_constraint_t {
    return objc.msg0<ca_constraint_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_constraint_t.attribute(self):ca_constraint_attribute_t {
    return objc.msg0<ca_constraint_attribute_t>(self as anyptr, objc.cached_sel(&s_attribute, 'attribute'))
}

pub fn ca_constraint_t.source_name(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_sourceName, 'sourceName'))
}

pub fn ca_constraint_t.source_attribute(self):ca_constraint_attribute_t {
    return objc.msg0<ca_constraint_attribute_t>(self as anyptr, objc.cached_sel(&s_sourceAttribute, 'sourceAttribute'))
}

pub fn ca_constraint_t.scale(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_scale, 'scale'))
}

pub fn ca_constraint_t.offset(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_offset, 'offset'))
}

pub fn ca_constraint_t.constraint_with_attribute_relative_to_attribute_scale_offset(ca_constraint_attribute_t attr, foundation.ns_string_t src_id, ca_constraint_attribute_t src_attr, f64 m, f64 c):ca_constraint_t {
    return objc.msg5<ca_constraint_t, ca_constraint_attribute_t, foundation.ns_string_t, ca_constraint_attribute_t, f64, f64>(ca_constraint_t.class(), objc.cached_sel(&s_constraintWithAttribute_relativeTo_attribute_scale_offset_, 'constraintWithAttribute:relativeTo:attribute:scale:offset:'), attr, src_id, src_attr, m, c)
}

pub fn ca_constraint_t.constraint_with_attribute_relative_to_attribute_offset(ca_constraint_attribute_t attr, foundation.ns_string_t src_id, ca_constraint_attribute_t src_attr, f64 c):ca_constraint_t {
    return objc.msg4<ca_constraint_t, ca_constraint_attribute_t, foundation.ns_string_t, ca_constraint_attribute_t, f64>(ca_constraint_t.class(), objc.cached_sel(&s_constraintWithAttribute_relativeTo_attribute_offset_, 'constraintWithAttribute:relativeTo:attribute:offset:'), attr, src_id, src_attr, c)
}

pub fn ca_constraint_t.constraint_with_attribute_relative_to_attribute(ca_constraint_attribute_t attr, foundation.ns_string_t src_id, ca_constraint_attribute_t src_attr):ca_constraint_t {
    return objc.msg3<ca_constraint_t, ca_constraint_attribute_t, foundation.ns_string_t, ca_constraint_attribute_t>(ca_constraint_t.class(), objc.cached_sel(&s_constraintWithAttribute_relativeTo_attribute_, 'constraintWithAttribute:relativeTo:attribute:'), attr, src_id, src_attr)
}

pub fn ca_constraint_t.init_with_attribute_relative_to_attribute_scale_offset(self, ca_constraint_attribute_t attr, foundation.ns_string_t src_id, ca_constraint_attribute_t src_attr, f64 m, f64 c):ca_constraint_t {
    return objc.msg5<ca_constraint_t, ca_constraint_attribute_t, foundation.ns_string_t, ca_constraint_attribute_t, f64, f64>(self as anyptr, objc.cached_sel(&s_initWithAttribute_relativeTo_attribute_scale_offset_, 'initWithAttribute:relativeTo:attribute:scale:offset:'), attr, src_id, src_attr, m, c)
}

// CADisplayLink, macOS 14
anyptr c_ca_display_link_t = null

pub fn ca_display_link_t.class():anyptr { return objc.cached_class(&c_ca_display_link_t, LIBRARY, 'CADisplayLink') }

pub fn ca_display_link_t.alloc():ca_display_link_t {
    return objc.msg0<ca_display_link_t>(ca_display_link_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_display_link_t.new():ca_display_link_t {
    return objc.msg0<ca_display_link_t>(ca_display_link_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_display_link_t.init(self):ca_display_link_t {
    return objc.msg0<ca_display_link_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_display_link_t.timestamp(self):f64 { // macOS 14
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_timestamp, 'timestamp'))
}

pub fn ca_display_link_t.duration(self):f64 { // macOS 14
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_duration, 'duration'))
}

pub fn ca_display_link_t.target_timestamp(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_targetTimestamp, 'targetTimestamp'))
}

pub fn ca_display_link_t.is_paused(self):bool { // macOS 14
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isPaused, 'isPaused'))
}

pub fn ca_display_link_t.set_paused(self, bool paused) { // macOS 14
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setPaused_, 'setPaused:'), paused)
}

pub fn ca_display_link_t.preferred_frame_rate_range(self):ca_frame_rate_range_t {
    return objc.msg0<ca_frame_rate_range_t>(self as anyptr, objc.cached_sel(&s_preferredFrameRateRange, 'preferredFrameRateRange'))
}

pub fn ca_display_link_t.set_preferred_frame_rate_range(self, ca_frame_rate_range_t preferred_frame_rate_range) {
    objc.msg1<void, ca_frame_rate_range_t>(self as anyptr, objc.cached_sel(&s_setPreferredFrameRateRange_, 'setPreferredFrameRateRange:'), preferred_frame_rate_range)
}

pub fn ca_display_link_t.add_to_run_loop_for_mode(self, foundation.ns_run_loop_t runloop, foundation.ns_string_t mode) { // macOS 14
    objc.msg2<void, foundation.ns_run_loop_t, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_addToRunLoop_forMode_, 'addToRunLoop:forMode:'), runloop, mode)
}

pub fn ca_display_link_t.remove_from_run_loop_for_mode(self, foundation.ns_run_loop_t runloop, foundation.ns_string_t mode) { // macOS 14
    objc.msg2<void, foundation.ns_run_loop_t, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_removeFromRunLoop_forMode_, 'removeFromRunLoop:forMode:'), runloop, mode)
}

pub fn ca_display_link_t.invalidate(self) { // macOS 14
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_invalidate, 'invalidate'))
}

// CAEDRMetadata
anyptr c_caedr_metadata_t = null

pub fn caedr_metadata_t.class():anyptr { return objc.cached_class(&c_caedr_metadata_t, LIBRARY, 'CAEDRMetadata') }

pub fn caedr_metadata_t.alloc():caedr_metadata_t {
    return objc.msg0<caedr_metadata_t>(caedr_metadata_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn caedr_metadata_t.hlg_metadata():caedr_metadata_t {
    return objc.msg0<caedr_metadata_t>(caedr_metadata_t.class(), objc.cached_sel(&s_HLGMetadata, 'HLGMetadata'))
}

pub fn caedr_metadata_t.is_available():bool { // macOS 13
    return objc.msg0<bool>(caedr_metadata_t.class(), objc.cached_sel(&s_isAvailable, 'isAvailable'))
}

pub fn caedr_metadata_t.hdr10_metadata_with_display_info_content_info_optical_output_scale(foundation.ns_data_t display_data, foundation.ns_data_t content_data, f32 scale):caedr_metadata_t {
    return objc.msg3<caedr_metadata_t, foundation.ns_data_t, foundation.ns_data_t, f32>(caedr_metadata_t.class(), objc.cached_sel(&s_HDR10MetadataWithDisplayInfo_contentInfo_opticalOutputScale_, 'HDR10MetadataWithDisplayInfo:contentInfo:opticalOutputScale:'), display_data, content_data, scale)
}

pub fn caedr_metadata_t.hdr10_metadata_with_min_luminance_max_luminance_optical_output_scale(f32 min_nits, f32 max_nits, f32 scale):caedr_metadata_t {
    return objc.msg3<caedr_metadata_t, f32, f32, f32>(caedr_metadata_t.class(), objc.cached_sel(&s_HDR10MetadataWithMinLuminance_maxLuminance_opticalOutputScale_, 'HDR10MetadataWithMinLuminance:maxLuminance:opticalOutputScale:'), min_nits, max_nits, scale)
}

pub fn caedr_metadata_t.hlg_metadata_with_ambient_viewing_environment(foundation.ns_data_t data):caedr_metadata_t { // macOS 14
    return objc.msg1<caedr_metadata_t, foundation.ns_data_t>(caedr_metadata_t.class(), objc.cached_sel(&s_HLGMetadataWithAmbientViewingEnvironment_, 'HLGMetadataWithAmbientViewingEnvironment:'), data)
}

// CAMetalLayer
anyptr c_ca_metal_layer_t = null

pub fn ca_metal_layer_t.class():anyptr { return objc.cached_class(&c_ca_metal_layer_t, LIBRARY, 'CAMetalLayer') }

pub fn ca_metal_layer_t.alloc():ca_metal_layer_t {
    return objc.msg0<ca_metal_layer_t>(ca_metal_layer_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_metal_layer_t.new():ca_metal_layer_t {
    return objc.msg0<ca_metal_layer_t>(ca_metal_layer_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_metal_layer_t.init(self):ca_metal_layer_t {
    return objc.msg0<ca_metal_layer_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_metal_layer_t.device(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_device, 'device'))
}

pub fn ca_metal_layer_t.set_device(self, anyptr device) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setDevice_, 'setDevice:'), device)
}

pub fn ca_metal_layer_t.preferred_device(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_preferredDevice, 'preferredDevice'))
}

pub fn ca_metal_layer_t.pixel_format(self):uint {
    return objc.msg0<uint>(self as anyptr, objc.cached_sel(&s_pixelFormat, 'pixelFormat'))
}

pub fn ca_metal_layer_t.set_pixel_format(self, uint pixel_format) {
    objc.msg1<void, uint>(self as anyptr, objc.cached_sel(&s_setPixelFormat_, 'setPixelFormat:'), pixel_format)
}

pub fn ca_metal_layer_t.framebuffer_only(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_framebufferOnly, 'framebufferOnly'))
}

pub fn ca_metal_layer_t.set_framebuffer_only(self, bool framebuffer_only) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setFramebufferOnly_, 'setFramebufferOnly:'), framebuffer_only)
}

pub fn ca_metal_layer_t.drawable_size(self):objc.size_t {
    return objc.msg0<objc.size_t>(self as anyptr, objc.cached_sel(&s_drawableSize, 'drawableSize'))
}

pub fn ca_metal_layer_t.set_drawable_size(self, objc.size_t drawable_size) {
    objc.msg1<void, objc.size_t>(self as anyptr, objc.cached_sel(&s_setDrawableSize_, 'setDrawableSize:'), drawable_size)
}

pub fn ca_metal_layer_t.maximum_drawable_count(self):uint {
    return objc.msg0<uint>(self as anyptr, objc.cached_sel(&s_maximumDrawableCount, 'maximumDrawableCount'))
}

pub fn ca_metal_layer_t.set_maximum_drawable_count(self, uint maximum_drawable_count) {
    objc.msg1<void, uint>(self as anyptr, objc.cached_sel(&s_setMaximumDrawableCount_, 'setMaximumDrawableCount:'), maximum_drawable_count)
}

pub fn ca_metal_layer_t.presents_with_transaction(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_presentsWithTransaction, 'presentsWithTransaction'))
}

pub fn ca_metal_layer_t.set_presents_with_transaction(self, bool presents_with_transaction) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setPresentsWithTransaction_, 'setPresentsWithTransaction:'), presents_with_transaction)
}

pub fn ca_metal_layer_t.colorspace(self):core_graphics.cg_color_space_t {
    return objc.msg0<core_graphics.cg_color_space_t>(self as anyptr, objc.cached_sel(&s_colorspace, 'colorspace'))
}

pub fn ca_metal_layer_t.set_colorspace(self, core_graphics.cg_color_space_t colorspace) {
    objc.msg1<void, core_graphics.cg_color_space_t>(self as anyptr, objc.cached_sel(&s_setColorspace_, 'setColorspace:'), colorspace)
}

pub fn ca_metal_layer_t.wants_extended_dynamic_range_content(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_wantsExtendedDynamicRangeContent, 'wantsExtendedDynamicRangeContent'))
}

pub fn ca_metal_layer_t.set_wants_extended_dynamic_range_content(self, bool wants_extended_dynamic_range_content) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setWantsExtendedDynamicRangeContent_, 'setWantsExtendedDynamicRangeContent:'), wants_extended_dynamic_range_content)
}

pub fn ca_metal_layer_t.edr_metadata(self):caedr_metadata_t {
    return objc.msg0<caedr_metadata_t>(self as anyptr, objc.cached_sel(&s_EDRMetadata, 'EDRMetadata'))
}

pub fn ca_metal_layer_t.set_edr_metadata(self, caedr_metadata_t edr_metadata) {
    objc.msg1<void, caedr_metadata_t>(self as anyptr, objc.cached_sel(&s_setEDRMetadata_, 'setEDRMetadata:'), edr_metadata)
}

pub fn ca_metal_layer_t.display_sync_enabled(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_displaySyncEnabled, 'displaySyncEnabled'))
}

pub fn ca_metal_layer_t.set_display_sync_enabled(self, bool display_sync_enabled) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setDisplaySyncEnabled_, 'setDisplaySyncEnabled:'), display_sync_enabled)
}

pub fn ca_metal_layer_t.allows_next_drawable_timeout(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_allowsNextDrawableTimeout, 'allowsNextDrawableTimeout'))
}

pub fn ca_metal_layer_t.set_allows_next_drawable_timeout(self, bool allows_next_drawable_timeout) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setAllowsNextDrawableTimeout_, 'setAllowsNextDrawableTimeout:'), allows_next_drawable_timeout)
}

pub fn ca_metal_layer_t.developer_hud_properties(self):foundation.ns_dictionary_t { // macOS 13
    return objc.msg0<foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_developerHUDProperties, 'developerHUDProperties'))
}

pub fn ca_metal_layer_t.set_developer_hud_properties(self, foundation.ns_dictionary_t developer_hud_properties) { // macOS 13
    objc.msg1<void, foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_setDeveloperHUDProperties_, 'setDeveloperHUDProperties:'), developer_hud_properties)
}

pub fn ca_metal_layer_t.residency_set(self):anyptr { // macOS 26
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_residencySet, 'residencySet'))
}

pub fn ca_metal_layer_t.next_drawable(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_nextDrawable, 'nextDrawable'))
}

// CAMetalDisplayLinkUpdate, macOS 14
anyptr c_ca_metal_display_link_update_t = null

pub fn ca_metal_display_link_update_t.class():anyptr { return objc.cached_class(&c_ca_metal_display_link_update_t, LIBRARY, 'CAMetalDisplayLinkUpdate') }

pub fn ca_metal_display_link_update_t.alloc():ca_metal_display_link_update_t {
    return objc.msg0<ca_metal_display_link_update_t>(ca_metal_display_link_update_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_metal_display_link_update_t.new():ca_metal_display_link_update_t {
    return objc.msg0<ca_metal_display_link_update_t>(ca_metal_display_link_update_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_metal_display_link_update_t.init(self):ca_metal_display_link_update_t {
    return objc.msg0<ca_metal_display_link_update_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_metal_display_link_update_t.drawable(self):anyptr { // macOS 14
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_drawable, 'drawable'))
}

pub fn ca_metal_display_link_update_t.target_timestamp(self):f64 { // macOS 14
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_targetTimestamp, 'targetTimestamp'))
}

pub fn ca_metal_display_link_update_t.target_presentation_timestamp(self):f64 { // macOS 14
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_targetPresentationTimestamp, 'targetPresentationTimestamp'))
}

// CAMetalDisplayLink, macOS 14
anyptr c_ca_metal_display_link_t = null

pub fn ca_metal_display_link_t.class():anyptr { return objc.cached_class(&c_ca_metal_display_link_t, LIBRARY, 'CAMetalDisplayLink') }

pub fn ca_metal_display_link_t.alloc():ca_metal_display_link_t {
    return objc.msg0<ca_metal_display_link_t>(ca_metal_display_link_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_metal_display_link_t.new():ca_metal_display_link_t {
    return objc.msg0<ca_metal_display_link_t>(ca_metal_display_link_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_metal_display_link_t.init(self):ca_metal_display_link_t {
    return objc.msg0<ca_metal_display_link_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_metal_display_link_t.delegate(self):anyptr { // macOS 14
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_delegate, 'delegate'))
}

pub fn ca_metal_display_link_t.set_delegate(self, anyptr delegate) { // macOS 14
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setDelegate_, 'setDelegate:'), delegate)
}

pub fn ca_metal_display_link_t.preferred_frame_latency(self):f32 { // macOS 14
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_preferredFrameLatency, 'preferredFrameLatency'))
}

pub fn ca_metal_display_link_t.set_preferred_frame_latency(self, f32 preferred_frame_latency) { // macOS 14
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setPreferredFrameLatency_, 'setPreferredFrameLatency:'), preferred_frame_latency)
}

pub fn ca_metal_display_link_t.preferred_frame_rate_range(self):ca_frame_rate_range_t { // macOS 14
    return objc.msg0<ca_frame_rate_range_t>(self as anyptr, objc.cached_sel(&s_preferredFrameRateRange, 'preferredFrameRateRange'))
}

pub fn ca_metal_display_link_t.set_preferred_frame_rate_range(self, ca_frame_rate_range_t preferred_frame_rate_range) { // macOS 14
    objc.msg1<void, ca_frame_rate_range_t>(self as anyptr, objc.cached_sel(&s_setPreferredFrameRateRange_, 'setPreferredFrameRateRange:'), preferred_frame_rate_range)
}

pub fn ca_metal_display_link_t.is_paused(self):bool { // macOS 14
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isPaused, 'isPaused'))
}

pub fn ca_metal_display_link_t.set_paused(self, bool paused) { // macOS 14
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setPaused_, 'setPaused:'), paused)
}

pub fn ca_metal_display_link_t.init_with_metal_layer(self, ca_metal_layer_t layer):ca_metal_display_link_t { // macOS 14
    return objc.msg1<ca_metal_display_link_t, ca_metal_layer_t>(self as anyptr, objc.cached_sel(&s_initWithMetalLayer_, 'initWithMetalLayer:'), layer)
}

pub fn ca_metal_display_link_t.add_to_run_loop_for_mode(self, foundation.ns_run_loop_t runloop, foundation.ns_string_t mode) { // macOS 14
    objc.msg2<void, foundation.ns_run_loop_t, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_addToRunLoop_forMode_, 'addToRunLoop:forMode:'), runloop, mode)
}

pub fn ca_metal_display_link_t.remove_from_run_loop_for_mode(self, foundation.ns_run_loop_t runloop, foundation.ns_string_t mode) { // macOS 14
    objc.msg2<void, foundation.ns_run_loop_t, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_removeFromRunLoop_forMode_, 'removeFromRunLoop:forMode:'), runloop, mode)
}

pub fn ca_metal_display_link_t.invalidate(self) { // macOS 14
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_invalidate, 'invalidate'))
}

// CAEmitterCell
anyptr c_ca_emitter_cell_t = null

pub fn ca_emitter_cell_t.class():anyptr { return objc.cached_class(&c_ca_emitter_cell_t, LIBRARY, 'CAEmitterCell') }

pub fn ca_emitter_cell_t.alloc():ca_emitter_cell_t {
    return objc.msg0<ca_emitter_cell_t>(ca_emitter_cell_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_emitter_cell_t.new():ca_emitter_cell_t {
    return objc.msg0<ca_emitter_cell_t>(ca_emitter_cell_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_emitter_cell_t.init(self):ca_emitter_cell_t {
    return objc.msg0<ca_emitter_cell_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_emitter_cell_t.name(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_name, 'name'))
}

pub fn ca_emitter_cell_t.set_name(self, foundation.ns_string_t name) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setName_, 'setName:'), name)
}

pub fn ca_emitter_cell_t.is_enabled(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isEnabled, 'isEnabled'))
}

pub fn ca_emitter_cell_t.set_enabled(self, bool enabled) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setEnabled_, 'setEnabled:'), enabled)
}

pub fn ca_emitter_cell_t.birth_rate(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_birthRate, 'birthRate'))
}

pub fn ca_emitter_cell_t.set_birth_rate(self, f32 birth_rate) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setBirthRate_, 'setBirthRate:'), birth_rate)
}

pub fn ca_emitter_cell_t.lifetime(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_lifetime, 'lifetime'))
}

pub fn ca_emitter_cell_t.set_lifetime(self, f32 lifetime) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setLifetime_, 'setLifetime:'), lifetime)
}

pub fn ca_emitter_cell_t.lifetime_range(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_lifetimeRange, 'lifetimeRange'))
}

pub fn ca_emitter_cell_t.set_lifetime_range(self, f32 lifetime_range) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setLifetimeRange_, 'setLifetimeRange:'), lifetime_range)
}

pub fn ca_emitter_cell_t.emission_latitude(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_emissionLatitude, 'emissionLatitude'))
}

pub fn ca_emitter_cell_t.set_emission_latitude(self, f64 emission_latitude) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setEmissionLatitude_, 'setEmissionLatitude:'), emission_latitude)
}

pub fn ca_emitter_cell_t.emission_longitude(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_emissionLongitude, 'emissionLongitude'))
}

pub fn ca_emitter_cell_t.set_emission_longitude(self, f64 emission_longitude) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setEmissionLongitude_, 'setEmissionLongitude:'), emission_longitude)
}

pub fn ca_emitter_cell_t.emission_range(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_emissionRange, 'emissionRange'))
}

pub fn ca_emitter_cell_t.set_emission_range(self, f64 emission_range) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setEmissionRange_, 'setEmissionRange:'), emission_range)
}

pub fn ca_emitter_cell_t.velocity(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_velocity, 'velocity'))
}

pub fn ca_emitter_cell_t.set_velocity(self, f64 velocity) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setVelocity_, 'setVelocity:'), velocity)
}

pub fn ca_emitter_cell_t.velocity_range(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_velocityRange, 'velocityRange'))
}

pub fn ca_emitter_cell_t.set_velocity_range(self, f64 velocity_range) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setVelocityRange_, 'setVelocityRange:'), velocity_range)
}

pub fn ca_emitter_cell_t.x_acceleration(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_xAcceleration, 'xAcceleration'))
}

pub fn ca_emitter_cell_t.set_x_acceleration(self, f64 x_acceleration) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setXAcceleration_, 'setXAcceleration:'), x_acceleration)
}

pub fn ca_emitter_cell_t.y_acceleration(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_yAcceleration, 'yAcceleration'))
}

pub fn ca_emitter_cell_t.set_y_acceleration(self, f64 y_acceleration) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setYAcceleration_, 'setYAcceleration:'), y_acceleration)
}

pub fn ca_emitter_cell_t.z_acceleration(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_zAcceleration, 'zAcceleration'))
}

pub fn ca_emitter_cell_t.set_z_acceleration(self, f64 z_acceleration) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setZAcceleration_, 'setZAcceleration:'), z_acceleration)
}

pub fn ca_emitter_cell_t.scale(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_scale, 'scale'))
}

pub fn ca_emitter_cell_t.set_scale(self, f64 scale) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setScale_, 'setScale:'), scale)
}

pub fn ca_emitter_cell_t.scale_range(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_scaleRange, 'scaleRange'))
}

pub fn ca_emitter_cell_t.set_scale_range(self, f64 scale_range) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setScaleRange_, 'setScaleRange:'), scale_range)
}

pub fn ca_emitter_cell_t.scale_speed(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_scaleSpeed, 'scaleSpeed'))
}

pub fn ca_emitter_cell_t.set_scale_speed(self, f64 scale_speed) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setScaleSpeed_, 'setScaleSpeed:'), scale_speed)
}

pub fn ca_emitter_cell_t.spin(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_spin, 'spin'))
}

pub fn ca_emitter_cell_t.set_spin(self, f64 spin) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setSpin_, 'setSpin:'), spin)
}

pub fn ca_emitter_cell_t.spin_range(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_spinRange, 'spinRange'))
}

pub fn ca_emitter_cell_t.set_spin_range(self, f64 spin_range) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setSpinRange_, 'setSpinRange:'), spin_range)
}

pub fn ca_emitter_cell_t.color(self):core_graphics.cg_color_t {
    return objc.msg0<core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_color, 'color'))
}

pub fn ca_emitter_cell_t.set_color(self, core_graphics.cg_color_t color) {
    objc.msg1<void, core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_setColor_, 'setColor:'), color)
}

pub fn ca_emitter_cell_t.red_range(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_redRange, 'redRange'))
}

pub fn ca_emitter_cell_t.set_red_range(self, f32 red_range) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setRedRange_, 'setRedRange:'), red_range)
}

pub fn ca_emitter_cell_t.green_range(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_greenRange, 'greenRange'))
}

pub fn ca_emitter_cell_t.set_green_range(self, f32 green_range) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setGreenRange_, 'setGreenRange:'), green_range)
}

pub fn ca_emitter_cell_t.blue_range(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_blueRange, 'blueRange'))
}

pub fn ca_emitter_cell_t.set_blue_range(self, f32 blue_range) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setBlueRange_, 'setBlueRange:'), blue_range)
}

pub fn ca_emitter_cell_t.alpha_range(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_alphaRange, 'alphaRange'))
}

pub fn ca_emitter_cell_t.set_alpha_range(self, f32 alpha_range) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setAlphaRange_, 'setAlphaRange:'), alpha_range)
}

pub fn ca_emitter_cell_t.red_speed(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_redSpeed, 'redSpeed'))
}

pub fn ca_emitter_cell_t.set_red_speed(self, f32 red_speed) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setRedSpeed_, 'setRedSpeed:'), red_speed)
}

pub fn ca_emitter_cell_t.green_speed(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_greenSpeed, 'greenSpeed'))
}

pub fn ca_emitter_cell_t.set_green_speed(self, f32 green_speed) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setGreenSpeed_, 'setGreenSpeed:'), green_speed)
}

pub fn ca_emitter_cell_t.blue_speed(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_blueSpeed, 'blueSpeed'))
}

pub fn ca_emitter_cell_t.set_blue_speed(self, f32 blue_speed) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setBlueSpeed_, 'setBlueSpeed:'), blue_speed)
}

pub fn ca_emitter_cell_t.alpha_speed(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_alphaSpeed, 'alphaSpeed'))
}

pub fn ca_emitter_cell_t.set_alpha_speed(self, f32 alpha_speed) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setAlphaSpeed_, 'setAlphaSpeed:'), alpha_speed)
}

pub fn ca_emitter_cell_t.contents(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_contents, 'contents'))
}

pub fn ca_emitter_cell_t.set_contents(self, anyptr contents) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setContents_, 'setContents:'), contents)
}

pub fn ca_emitter_cell_t.contents_rect(self):objc.rect_t {
    return objc.msg0<objc.rect_t>(self as anyptr, objc.cached_sel(&s_contentsRect, 'contentsRect'))
}

pub fn ca_emitter_cell_t.set_contents_rect(self, objc.rect_t contents_rect) {
    objc.msg1<void, objc.rect_t>(self as anyptr, objc.cached_sel(&s_setContentsRect_, 'setContentsRect:'), contents_rect)
}

pub fn ca_emitter_cell_t.contents_scale(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_contentsScale, 'contentsScale'))
}

pub fn ca_emitter_cell_t.set_contents_scale(self, f64 contents_scale) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setContentsScale_, 'setContentsScale:'), contents_scale)
}

pub fn ca_emitter_cell_t.minification_filter(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_minificationFilter, 'minificationFilter'))
}

pub fn ca_emitter_cell_t.set_minification_filter(self, foundation.ns_string_t minification_filter) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setMinificationFilter_, 'setMinificationFilter:'), minification_filter)
}

pub fn ca_emitter_cell_t.magnification_filter(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_magnificationFilter, 'magnificationFilter'))
}

pub fn ca_emitter_cell_t.set_magnification_filter(self, foundation.ns_string_t magnification_filter) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setMagnificationFilter_, 'setMagnificationFilter:'), magnification_filter)
}

pub fn ca_emitter_cell_t.minification_filter_bias(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_minificationFilterBias, 'minificationFilterBias'))
}

pub fn ca_emitter_cell_t.set_minification_filter_bias(self, f32 minification_filter_bias) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setMinificationFilterBias_, 'setMinificationFilterBias:'), minification_filter_bias)
}

pub fn ca_emitter_cell_t.emitter_cells(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_emitterCells, 'emitterCells'))
}

pub fn ca_emitter_cell_t.set_emitter_cells(self, foundation.ns_array_t emitter_cells) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setEmitterCells_, 'setEmitterCells:'), emitter_cells)
}

pub fn ca_emitter_cell_t.style(self):foundation.ns_dictionary_t {
    return objc.msg0<foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_style, 'style'))
}

pub fn ca_emitter_cell_t.set_style(self, foundation.ns_dictionary_t style) {
    objc.msg1<void, foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_setStyle_, 'setStyle:'), style)
}

pub fn ca_emitter_cell_t.emitter_cell():ca_emitter_cell_t {
    return objc.msg0<ca_emitter_cell_t>(ca_emitter_cell_t.class(), objc.cached_sel(&s_emitterCell, 'emitterCell'))
}

pub fn ca_emitter_cell_t.default_value_for_key(foundation.ns_string_t key):anyptr {
    return objc.msg1<anyptr, foundation.ns_string_t>(ca_emitter_cell_t.class(), objc.cached_sel(&s_defaultValueForKey_, 'defaultValueForKey:'), key)
}

pub fn ca_emitter_cell_t.should_archive_value_for_key(self, foundation.ns_string_t key):bool {
    return objc.msg1<bool, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_shouldArchiveValueForKey_, 'shouldArchiveValueForKey:'), key)
}

// CAEmitterLayer
anyptr c_ca_emitter_layer_t = null

pub fn ca_emitter_layer_t.class():anyptr { return objc.cached_class(&c_ca_emitter_layer_t, LIBRARY, 'CAEmitterLayer') }

pub fn ca_emitter_layer_t.alloc():ca_emitter_layer_t {
    return objc.msg0<ca_emitter_layer_t>(ca_emitter_layer_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_emitter_layer_t.new():ca_emitter_layer_t {
    return objc.msg0<ca_emitter_layer_t>(ca_emitter_layer_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_emitter_layer_t.init(self):ca_emitter_layer_t {
    return objc.msg0<ca_emitter_layer_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_emitter_layer_t.emitter_cells(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_emitterCells, 'emitterCells'))
}

pub fn ca_emitter_layer_t.set_emitter_cells(self, foundation.ns_array_t emitter_cells) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setEmitterCells_, 'setEmitterCells:'), emitter_cells)
}

pub fn ca_emitter_layer_t.birth_rate(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_birthRate, 'birthRate'))
}

pub fn ca_emitter_layer_t.set_birth_rate(self, f32 birth_rate) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setBirthRate_, 'setBirthRate:'), birth_rate)
}

pub fn ca_emitter_layer_t.lifetime(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_lifetime, 'lifetime'))
}

pub fn ca_emitter_layer_t.set_lifetime(self, f32 lifetime) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setLifetime_, 'setLifetime:'), lifetime)
}

pub fn ca_emitter_layer_t.emitter_position(self):objc.point_t {
    return objc.msg0<objc.point_t>(self as anyptr, objc.cached_sel(&s_emitterPosition, 'emitterPosition'))
}

pub fn ca_emitter_layer_t.set_emitter_position(self, objc.point_t emitter_position) {
    objc.msg1<void, objc.point_t>(self as anyptr, objc.cached_sel(&s_setEmitterPosition_, 'setEmitterPosition:'), emitter_position)
}

pub fn ca_emitter_layer_t.emitter_z_position(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_emitterZPosition, 'emitterZPosition'))
}

pub fn ca_emitter_layer_t.set_emitter_z_position(self, f64 emitter_z_position) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setEmitterZPosition_, 'setEmitterZPosition:'), emitter_z_position)
}

pub fn ca_emitter_layer_t.emitter_size(self):objc.size_t {
    return objc.msg0<objc.size_t>(self as anyptr, objc.cached_sel(&s_emitterSize, 'emitterSize'))
}

pub fn ca_emitter_layer_t.set_emitter_size(self, objc.size_t emitter_size) {
    objc.msg1<void, objc.size_t>(self as anyptr, objc.cached_sel(&s_setEmitterSize_, 'setEmitterSize:'), emitter_size)
}

pub fn ca_emitter_layer_t.emitter_depth(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_emitterDepth, 'emitterDepth'))
}

pub fn ca_emitter_layer_t.set_emitter_depth(self, f64 emitter_depth) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setEmitterDepth_, 'setEmitterDepth:'), emitter_depth)
}

pub fn ca_emitter_layer_t.emitter_shape(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_emitterShape, 'emitterShape'))
}

pub fn ca_emitter_layer_t.set_emitter_shape(self, foundation.ns_string_t emitter_shape) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setEmitterShape_, 'setEmitterShape:'), emitter_shape)
}

pub fn ca_emitter_layer_t.emitter_mode(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_emitterMode, 'emitterMode'))
}

pub fn ca_emitter_layer_t.set_emitter_mode(self, foundation.ns_string_t emitter_mode) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setEmitterMode_, 'setEmitterMode:'), emitter_mode)
}

pub fn ca_emitter_layer_t.render_mode(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_renderMode, 'renderMode'))
}

pub fn ca_emitter_layer_t.set_render_mode(self, foundation.ns_string_t render_mode) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setRenderMode_, 'setRenderMode:'), render_mode)
}

pub fn ca_emitter_layer_t.preserves_depth(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_preservesDepth, 'preservesDepth'))
}

pub fn ca_emitter_layer_t.set_preserves_depth(self, bool preserves_depth) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setPreservesDepth_, 'setPreservesDepth:'), preserves_depth)
}

pub fn ca_emitter_layer_t.velocity(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_velocity, 'velocity'))
}

pub fn ca_emitter_layer_t.set_velocity(self, f32 velocity) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setVelocity_, 'setVelocity:'), velocity)
}

pub fn ca_emitter_layer_t.scale(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_scale, 'scale'))
}

pub fn ca_emitter_layer_t.set_scale(self, f32 scale) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setScale_, 'setScale:'), scale)
}

pub fn ca_emitter_layer_t.spin(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_spin, 'spin'))
}

pub fn ca_emitter_layer_t.set_spin(self, f32 spin) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setSpin_, 'setSpin:'), spin)
}

pub fn ca_emitter_layer_t.seed(self):u32 {
    return objc.msg0<u32>(self as anyptr, objc.cached_sel(&s_seed, 'seed'))
}

pub fn ca_emitter_layer_t.set_seed(self, u32 seed) {
    objc.msg1<void, u32>(self as anyptr, objc.cached_sel(&s_setSeed_, 'setSeed:'), seed)
}

// CAMediaTimingFunction
anyptr c_ca_media_timing_function_t = null

pub fn ca_media_timing_function_t.class():anyptr { return objc.cached_class(&c_ca_media_timing_function_t, LIBRARY, 'CAMediaTimingFunction') }

pub fn ca_media_timing_function_t.alloc():ca_media_timing_function_t {
    return objc.msg0<ca_media_timing_function_t>(ca_media_timing_function_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_media_timing_function_t.new():ca_media_timing_function_t {
    return objc.msg0<ca_media_timing_function_t>(ca_media_timing_function_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_media_timing_function_t.init(self):ca_media_timing_function_t {
    return objc.msg0<ca_media_timing_function_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_media_timing_function_t.function_with_name(foundation.ns_string_t name):ca_media_timing_function_t {
    return objc.msg1<ca_media_timing_function_t, foundation.ns_string_t>(ca_media_timing_function_t.class(), objc.cached_sel(&s_functionWithName_, 'functionWithName:'), name)
}

pub fn ca_media_timing_function_t.function_with_control_points(f32 c1x, f32 c1y, f32 c2x, f32 c2y):ca_media_timing_function_t {
    return objc.msg4<ca_media_timing_function_t, f32, f32, f32, f32>(ca_media_timing_function_t.class(), objc.cached_sel(&s_functionWithControlPoints____, 'functionWithControlPoints::::'), c1x, c1y, c2x, c2y)
}

pub fn ca_media_timing_function_t.init_with_control_points(self, f32 c1x, f32 c1y, f32 c2x, f32 c2y):ca_media_timing_function_t {
    return objc.msg4<ca_media_timing_function_t, f32, f32, f32, f32>(self as anyptr, objc.cached_sel(&s_initWithControlPoints____, 'initWithControlPoints::::'), c1x, c1y, c2x, c2y)
}

pub fn ca_media_timing_function_t.get_control_point_at_index_values(self, u64 idx, ptr<f32> ptr_) {
    objc.msg2<void, u64, ptr<f32>>(self as anyptr, objc.cached_sel(&s_getControlPointAtIndex_values_, 'getControlPointAtIndex:values:'), idx, ptr_)
}

// CAGradientLayer
anyptr c_ca_gradient_layer_t = null

pub fn ca_gradient_layer_t.class():anyptr { return objc.cached_class(&c_ca_gradient_layer_t, LIBRARY, 'CAGradientLayer') }

pub fn ca_gradient_layer_t.alloc():ca_gradient_layer_t {
    return objc.msg0<ca_gradient_layer_t>(ca_gradient_layer_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_gradient_layer_t.new():ca_gradient_layer_t {
    return objc.msg0<ca_gradient_layer_t>(ca_gradient_layer_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_gradient_layer_t.init(self):ca_gradient_layer_t {
    return objc.msg0<ca_gradient_layer_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_gradient_layer_t.colors(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_colors, 'colors'))
}

pub fn ca_gradient_layer_t.set_colors(self, foundation.ns_array_t colors) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setColors_, 'setColors:'), colors)
}

pub fn ca_gradient_layer_t.locations(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_locations, 'locations'))
}

pub fn ca_gradient_layer_t.set_locations(self, foundation.ns_array_t locations) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setLocations_, 'setLocations:'), locations)
}

pub fn ca_gradient_layer_t.start_point(self):objc.point_t {
    return objc.msg0<objc.point_t>(self as anyptr, objc.cached_sel(&s_startPoint, 'startPoint'))
}

pub fn ca_gradient_layer_t.set_start_point(self, objc.point_t start_point) {
    objc.msg1<void, objc.point_t>(self as anyptr, objc.cached_sel(&s_setStartPoint_, 'setStartPoint:'), start_point)
}

pub fn ca_gradient_layer_t.end_point(self):objc.point_t {
    return objc.msg0<objc.point_t>(self as anyptr, objc.cached_sel(&s_endPoint, 'endPoint'))
}

pub fn ca_gradient_layer_t.set_end_point(self, objc.point_t end_point) {
    objc.msg1<void, objc.point_t>(self as anyptr, objc.cached_sel(&s_setEndPoint_, 'setEndPoint:'), end_point)
}

pub fn ca_gradient_layer_t.type_(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_type, 'type'))
}

pub fn ca_gradient_layer_t.set_type(self, foundation.ns_string_t type_) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setType_, 'setType:'), type_)
}

// CARemoteLayerClient
anyptr c_ca_remote_layer_client_t = null

pub fn ca_remote_layer_client_t.class():anyptr { return objc.cached_class(&c_ca_remote_layer_client_t, LIBRARY, 'CARemoteLayerClient') }

pub fn ca_remote_layer_client_t.alloc():ca_remote_layer_client_t {
    return objc.msg0<ca_remote_layer_client_t>(ca_remote_layer_client_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_remote_layer_client_t.new():ca_remote_layer_client_t {
    return objc.msg0<ca_remote_layer_client_t>(ca_remote_layer_client_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_remote_layer_client_t.init(self):ca_remote_layer_client_t {
    return objc.msg0<ca_remote_layer_client_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_remote_layer_client_t.client_id(self):u32 {
    return objc.msg0<u32>(self as anyptr, objc.cached_sel(&s_clientId, 'clientId'))
}

pub fn ca_remote_layer_client_t.layer(self):ca_layer_t {
    return objc.msg0<ca_layer_t>(self as anyptr, objc.cached_sel(&s_layer, 'layer'))
}

pub fn ca_remote_layer_client_t.set_layer(self, ca_layer_t layer) {
    objc.msg1<void, ca_layer_t>(self as anyptr, objc.cached_sel(&s_setLayer_, 'setLayer:'), layer)
}

pub fn ca_remote_layer_client_t.init_with_server_port(self, u32 port):ca_remote_layer_client_t {
    return objc.msg1<ca_remote_layer_client_t, u32>(self as anyptr, objc.cached_sel(&s_initWithServerPort_, 'initWithServerPort:'), port)
}

pub fn ca_remote_layer_client_t.invalidate(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_invalidate, 'invalidate'))
}

// CARemoteLayerServer
anyptr c_ca_remote_layer_server_t = null

pub fn ca_remote_layer_server_t.class():anyptr { return objc.cached_class(&c_ca_remote_layer_server_t, LIBRARY, 'CARemoteLayerServer') }

pub fn ca_remote_layer_server_t.alloc():ca_remote_layer_server_t {
    return objc.msg0<ca_remote_layer_server_t>(ca_remote_layer_server_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_remote_layer_server_t.new():ca_remote_layer_server_t {
    return objc.msg0<ca_remote_layer_server_t>(ca_remote_layer_server_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_remote_layer_server_t.init(self):ca_remote_layer_server_t {
    return objc.msg0<ca_remote_layer_server_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_remote_layer_server_t.server_port(self):u32 {
    return objc.msg0<u32>(self as anyptr, objc.cached_sel(&s_serverPort, 'serverPort'))
}

pub fn ca_remote_layer_server_t.shared_server():ca_remote_layer_server_t {
    return objc.msg0<ca_remote_layer_server_t>(ca_remote_layer_server_t.class(), objc.cached_sel(&s_sharedServer, 'sharedServer'))
}

// CARenderer
anyptr c_ca_renderer_t = null

pub fn ca_renderer_t.class():anyptr { return objc.cached_class(&c_ca_renderer_t, LIBRARY, 'CARenderer') }

pub fn ca_renderer_t.alloc():ca_renderer_t {
    return objc.msg0<ca_renderer_t>(ca_renderer_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_renderer_t.new():ca_renderer_t {
    return objc.msg0<ca_renderer_t>(ca_renderer_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_renderer_t.init(self):ca_renderer_t {
    return objc.msg0<ca_renderer_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_renderer_t.layer(self):ca_layer_t {
    return objc.msg0<ca_layer_t>(self as anyptr, objc.cached_sel(&s_layer, 'layer'))
}

pub fn ca_renderer_t.set_layer(self, ca_layer_t layer) {
    objc.msg1<void, ca_layer_t>(self as anyptr, objc.cached_sel(&s_setLayer_, 'setLayer:'), layer)
}

pub fn ca_renderer_t.bounds(self):objc.rect_t {
    return objc.msg0<objc.rect_t>(self as anyptr, objc.cached_sel(&s_bounds, 'bounds'))
}

pub fn ca_renderer_t.set_bounds(self, objc.rect_t bounds) {
    objc.msg1<void, objc.rect_t>(self as anyptr, objc.cached_sel(&s_setBounds_, 'setBounds:'), bounds)
}

pub fn ca_renderer_t.renderer_with_mtl_texture_options(anyptr tex, foundation.ns_dictionary_t dict):ca_renderer_t {
    return objc.msg2<ca_renderer_t, anyptr, foundation.ns_dictionary_t>(ca_renderer_t.class(), objc.cached_sel(&s_rendererWithMTLTexture_options_, 'rendererWithMTLTexture:options:'), tex, dict)
}

pub fn ca_renderer_t.begin_frame_at_time_time_stamp(self, f64 t, anyptr ts) {
    objc.msg2<void, f64, anyptr>(self as anyptr, objc.cached_sel(&s_beginFrameAtTime_timeStamp_, 'beginFrameAtTime:timeStamp:'), t, ts)
}

pub fn ca_renderer_t.update_bounds(self):objc.rect_t {
    return objc.msg0<objc.rect_t>(self as anyptr, objc.cached_sel(&s_updateBounds, 'updateBounds'))
}

pub fn ca_renderer_t.add_update_rect(self, objc.rect_t r) {
    objc.msg1<void, objc.rect_t>(self as anyptr, objc.cached_sel(&s_addUpdateRect_, 'addUpdateRect:'), r)
}

pub fn ca_renderer_t.render(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_render, 'render'))
}

pub fn ca_renderer_t.next_frame_time(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_nextFrameTime, 'nextFrameTime'))
}

pub fn ca_renderer_t.end_frame(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_endFrame, 'endFrame'))
}

pub fn ca_renderer_t.set_destination(self, anyptr tex) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setDestination_, 'setDestination:'), tex)
}

// CAReplicatorLayer
anyptr c_ca_replicator_layer_t = null

pub fn ca_replicator_layer_t.class():anyptr { return objc.cached_class(&c_ca_replicator_layer_t, LIBRARY, 'CAReplicatorLayer') }

pub fn ca_replicator_layer_t.alloc():ca_replicator_layer_t {
    return objc.msg0<ca_replicator_layer_t>(ca_replicator_layer_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_replicator_layer_t.new():ca_replicator_layer_t {
    return objc.msg0<ca_replicator_layer_t>(ca_replicator_layer_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_replicator_layer_t.init(self):ca_replicator_layer_t {
    return objc.msg0<ca_replicator_layer_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_replicator_layer_t.instance_count(self):int {
    return objc.msg0<int>(self as anyptr, objc.cached_sel(&s_instanceCount, 'instanceCount'))
}

pub fn ca_replicator_layer_t.set_instance_count(self, int instance_count) {
    objc.msg1<void, int>(self as anyptr, objc.cached_sel(&s_setInstanceCount_, 'setInstanceCount:'), instance_count)
}

pub fn ca_replicator_layer_t.preserves_depth(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_preservesDepth, 'preservesDepth'))
}

pub fn ca_replicator_layer_t.set_preserves_depth(self, bool preserves_depth) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setPreservesDepth_, 'setPreservesDepth:'), preserves_depth)
}

pub fn ca_replicator_layer_t.instance_delay(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_instanceDelay, 'instanceDelay'))
}

pub fn ca_replicator_layer_t.set_instance_delay(self, f64 instance_delay) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setInstanceDelay_, 'setInstanceDelay:'), instance_delay)
}

pub fn ca_replicator_layer_t.instance_transform(self):ca_transform3d_t {
    return objc.msg0<ca_transform3d_t>(self as anyptr, objc.cached_sel(&s_instanceTransform, 'instanceTransform'))
}

pub fn ca_replicator_layer_t.set_instance_transform(self, ca_transform3d_t instance_transform) {
    objc.msg1<void, ca_transform3d_t>(self as anyptr, objc.cached_sel(&s_setInstanceTransform_, 'setInstanceTransform:'), instance_transform)
}

pub fn ca_replicator_layer_t.instance_color(self):core_graphics.cg_color_t {
    return objc.msg0<core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_instanceColor, 'instanceColor'))
}

pub fn ca_replicator_layer_t.set_instance_color(self, core_graphics.cg_color_t instance_color) {
    objc.msg1<void, core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_setInstanceColor_, 'setInstanceColor:'), instance_color)
}

pub fn ca_replicator_layer_t.instance_red_offset(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_instanceRedOffset, 'instanceRedOffset'))
}

pub fn ca_replicator_layer_t.set_instance_red_offset(self, f32 instance_red_offset) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setInstanceRedOffset_, 'setInstanceRedOffset:'), instance_red_offset)
}

pub fn ca_replicator_layer_t.instance_green_offset(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_instanceGreenOffset, 'instanceGreenOffset'))
}

pub fn ca_replicator_layer_t.set_instance_green_offset(self, f32 instance_green_offset) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setInstanceGreenOffset_, 'setInstanceGreenOffset:'), instance_green_offset)
}

pub fn ca_replicator_layer_t.instance_blue_offset(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_instanceBlueOffset, 'instanceBlueOffset'))
}

pub fn ca_replicator_layer_t.set_instance_blue_offset(self, f32 instance_blue_offset) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setInstanceBlueOffset_, 'setInstanceBlueOffset:'), instance_blue_offset)
}

pub fn ca_replicator_layer_t.instance_alpha_offset(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_instanceAlphaOffset, 'instanceAlphaOffset'))
}

pub fn ca_replicator_layer_t.set_instance_alpha_offset(self, f32 instance_alpha_offset) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setInstanceAlphaOffset_, 'setInstanceAlphaOffset:'), instance_alpha_offset)
}

// CAScrollLayer
anyptr c_ca_scroll_layer_t = null

pub fn ca_scroll_layer_t.class():anyptr { return objc.cached_class(&c_ca_scroll_layer_t, LIBRARY, 'CAScrollLayer') }

pub fn ca_scroll_layer_t.alloc():ca_scroll_layer_t {
    return objc.msg0<ca_scroll_layer_t>(ca_scroll_layer_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_scroll_layer_t.new():ca_scroll_layer_t {
    return objc.msg0<ca_scroll_layer_t>(ca_scroll_layer_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_scroll_layer_t.init(self):ca_scroll_layer_t {
    return objc.msg0<ca_scroll_layer_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_scroll_layer_t.scroll_mode(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_scrollMode, 'scrollMode'))
}

pub fn ca_scroll_layer_t.set_scroll_mode(self, foundation.ns_string_t scroll_mode) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setScrollMode_, 'setScrollMode:'), scroll_mode)
}

pub fn ca_scroll_layer_t.scroll_to_point(self, objc.point_t p) {
    objc.msg1<void, objc.point_t>(self as anyptr, objc.cached_sel(&s_scrollToPoint_, 'scrollToPoint:'), p)
}

pub fn ca_scroll_layer_t.scroll_to_rect(self, objc.rect_t r) {
    objc.msg1<void, objc.rect_t>(self as anyptr, objc.cached_sel(&s_scrollToRect_, 'scrollToRect:'), r)
}

// CAShapeLayer
anyptr c_ca_shape_layer_t = null

pub fn ca_shape_layer_t.class():anyptr { return objc.cached_class(&c_ca_shape_layer_t, LIBRARY, 'CAShapeLayer') }

pub fn ca_shape_layer_t.alloc():ca_shape_layer_t {
    return objc.msg0<ca_shape_layer_t>(ca_shape_layer_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_shape_layer_t.new():ca_shape_layer_t {
    return objc.msg0<ca_shape_layer_t>(ca_shape_layer_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_shape_layer_t.init(self):ca_shape_layer_t {
    return objc.msg0<ca_shape_layer_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_shape_layer_t.path(self):core_graphics.cg_path_t {
    return objc.msg0<core_graphics.cg_path_t>(self as anyptr, objc.cached_sel(&s_path, 'path'))
}

pub fn ca_shape_layer_t.set_path(self, core_graphics.cg_path_t path) {
    objc.msg1<void, core_graphics.cg_path_t>(self as anyptr, objc.cached_sel(&s_setPath_, 'setPath:'), path)
}

pub fn ca_shape_layer_t.fill_color(self):core_graphics.cg_color_t {
    return objc.msg0<core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_fillColor, 'fillColor'))
}

pub fn ca_shape_layer_t.set_fill_color(self, core_graphics.cg_color_t fill_color) {
    objc.msg1<void, core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_setFillColor_, 'setFillColor:'), fill_color)
}

pub fn ca_shape_layer_t.fill_rule(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_fillRule, 'fillRule'))
}

pub fn ca_shape_layer_t.set_fill_rule(self, foundation.ns_string_t fill_rule) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setFillRule_, 'setFillRule:'), fill_rule)
}

pub fn ca_shape_layer_t.stroke_color(self):core_graphics.cg_color_t {
    return objc.msg0<core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_strokeColor, 'strokeColor'))
}

pub fn ca_shape_layer_t.set_stroke_color(self, core_graphics.cg_color_t stroke_color) {
    objc.msg1<void, core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_setStrokeColor_, 'setStrokeColor:'), stroke_color)
}

pub fn ca_shape_layer_t.stroke_start(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_strokeStart, 'strokeStart'))
}

pub fn ca_shape_layer_t.set_stroke_start(self, f64 stroke_start) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setStrokeStart_, 'setStrokeStart:'), stroke_start)
}

pub fn ca_shape_layer_t.stroke_end(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_strokeEnd, 'strokeEnd'))
}

pub fn ca_shape_layer_t.set_stroke_end(self, f64 stroke_end) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setStrokeEnd_, 'setStrokeEnd:'), stroke_end)
}

pub fn ca_shape_layer_t.line_width(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_lineWidth, 'lineWidth'))
}

pub fn ca_shape_layer_t.set_line_width(self, f64 line_width) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setLineWidth_, 'setLineWidth:'), line_width)
}

pub fn ca_shape_layer_t.miter_limit(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_miterLimit, 'miterLimit'))
}

pub fn ca_shape_layer_t.set_miter_limit(self, f64 miter_limit) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setMiterLimit_, 'setMiterLimit:'), miter_limit)
}

pub fn ca_shape_layer_t.line_cap(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_lineCap, 'lineCap'))
}

pub fn ca_shape_layer_t.set_line_cap(self, foundation.ns_string_t line_cap) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setLineCap_, 'setLineCap:'), line_cap)
}

pub fn ca_shape_layer_t.line_join(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_lineJoin, 'lineJoin'))
}

pub fn ca_shape_layer_t.set_line_join(self, foundation.ns_string_t line_join) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setLineJoin_, 'setLineJoin:'), line_join)
}

pub fn ca_shape_layer_t.line_dash_phase(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_lineDashPhase, 'lineDashPhase'))
}

pub fn ca_shape_layer_t.set_line_dash_phase(self, f64 line_dash_phase) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setLineDashPhase_, 'setLineDashPhase:'), line_dash_phase)
}

pub fn ca_shape_layer_t.line_dash_pattern(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_lineDashPattern, 'lineDashPattern'))
}

pub fn ca_shape_layer_t.set_line_dash_pattern(self, foundation.ns_array_t line_dash_pattern) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setLineDashPattern_, 'setLineDashPattern:'), line_dash_pattern)
}

// CATextLayer
anyptr c_ca_text_layer_t = null

pub fn ca_text_layer_t.class():anyptr { return objc.cached_class(&c_ca_text_layer_t, LIBRARY, 'CATextLayer') }

pub fn ca_text_layer_t.alloc():ca_text_layer_t {
    return objc.msg0<ca_text_layer_t>(ca_text_layer_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_text_layer_t.new():ca_text_layer_t {
    return objc.msg0<ca_text_layer_t>(ca_text_layer_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_text_layer_t.init(self):ca_text_layer_t {
    return objc.msg0<ca_text_layer_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_text_layer_t.string_(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_string, 'string'))
}

pub fn ca_text_layer_t.set_string(self, anyptr string_) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setString_, 'setString:'), string_)
}

pub fn ca_text_layer_t.font(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_font, 'font'))
}

pub fn ca_text_layer_t.set_font(self, anyptr font) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setFont_, 'setFont:'), font)
}

pub fn ca_text_layer_t.font_size(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_fontSize, 'fontSize'))
}

pub fn ca_text_layer_t.set_font_size(self, f64 font_size) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setFontSize_, 'setFontSize:'), font_size)
}

pub fn ca_text_layer_t.foreground_color(self):core_graphics.cg_color_t {
    return objc.msg0<core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_foregroundColor, 'foregroundColor'))
}

pub fn ca_text_layer_t.set_foreground_color(self, core_graphics.cg_color_t foreground_color) {
    objc.msg1<void, core_graphics.cg_color_t>(self as anyptr, objc.cached_sel(&s_setForegroundColor_, 'setForegroundColor:'), foreground_color)
}

pub fn ca_text_layer_t.is_wrapped(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isWrapped, 'isWrapped'))
}

pub fn ca_text_layer_t.set_wrapped(self, bool wrapped) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setWrapped_, 'setWrapped:'), wrapped)
}

pub fn ca_text_layer_t.truncation_mode(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_truncationMode, 'truncationMode'))
}

pub fn ca_text_layer_t.set_truncation_mode(self, foundation.ns_string_t truncation_mode) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setTruncationMode_, 'setTruncationMode:'), truncation_mode)
}

pub fn ca_text_layer_t.alignment_mode(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_alignmentMode, 'alignmentMode'))
}

pub fn ca_text_layer_t.set_alignment_mode(self, foundation.ns_string_t alignment_mode) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setAlignmentMode_, 'setAlignmentMode:'), alignment_mode)
}

pub fn ca_text_layer_t.allows_font_subpixel_quantization(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_allowsFontSubpixelQuantization, 'allowsFontSubpixelQuantization'))
}

pub fn ca_text_layer_t.set_allows_font_subpixel_quantization(self, bool allows_font_subpixel_quantization) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setAllowsFontSubpixelQuantization_, 'setAllowsFontSubpixelQuantization:'), allows_font_subpixel_quantization)
}

// CATiledLayer
anyptr c_ca_tiled_layer_t = null

pub fn ca_tiled_layer_t.class():anyptr { return objc.cached_class(&c_ca_tiled_layer_t, LIBRARY, 'CATiledLayer') }

pub fn ca_tiled_layer_t.alloc():ca_tiled_layer_t {
    return objc.msg0<ca_tiled_layer_t>(ca_tiled_layer_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_tiled_layer_t.new():ca_tiled_layer_t {
    return objc.msg0<ca_tiled_layer_t>(ca_tiled_layer_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_tiled_layer_t.init(self):ca_tiled_layer_t {
    return objc.msg0<ca_tiled_layer_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_tiled_layer_t.levels_of_detail(self):u64 {
    return objc.msg0<u64>(self as anyptr, objc.cached_sel(&s_levelsOfDetail, 'levelsOfDetail'))
}

pub fn ca_tiled_layer_t.set_levels_of_detail(self, u64 levels_of_detail) {
    objc.msg1<void, u64>(self as anyptr, objc.cached_sel(&s_setLevelsOfDetail_, 'setLevelsOfDetail:'), levels_of_detail)
}

pub fn ca_tiled_layer_t.levels_of_detail_bias(self):u64 {
    return objc.msg0<u64>(self as anyptr, objc.cached_sel(&s_levelsOfDetailBias, 'levelsOfDetailBias'))
}

pub fn ca_tiled_layer_t.set_levels_of_detail_bias(self, u64 levels_of_detail_bias) {
    objc.msg1<void, u64>(self as anyptr, objc.cached_sel(&s_setLevelsOfDetailBias_, 'setLevelsOfDetailBias:'), levels_of_detail_bias)
}

pub fn ca_tiled_layer_t.tile_size(self):objc.size_t {
    return objc.msg0<objc.size_t>(self as anyptr, objc.cached_sel(&s_tileSize, 'tileSize'))
}

pub fn ca_tiled_layer_t.set_tile_size(self, objc.size_t tile_size) {
    objc.msg1<void, objc.size_t>(self as anyptr, objc.cached_sel(&s_setTileSize_, 'setTileSize:'), tile_size)
}

pub fn ca_tiled_layer_t.fade_duration():f64 {
    return objc.msg0<f64>(ca_tiled_layer_t.class(), objc.cached_sel(&s_fadeDuration, 'fadeDuration'))
}

// CATransaction
anyptr c_ca_transaction_t = null

pub fn ca_transaction_t.class():anyptr { return objc.cached_class(&c_ca_transaction_t, LIBRARY, 'CATransaction') }

pub fn ca_transaction_t.alloc():ca_transaction_t {
    return objc.msg0<ca_transaction_t>(ca_transaction_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_transaction_t.new():ca_transaction_t {
    return objc.msg0<ca_transaction_t>(ca_transaction_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_transaction_t.init(self):ca_transaction_t {
    return objc.msg0<ca_transaction_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_transaction_t.begin() {
    objc.msg0<void>(ca_transaction_t.class(), objc.cached_sel(&s_begin, 'begin'))
}

pub fn ca_transaction_t.commit() {
    objc.msg0<void>(ca_transaction_t.class(), objc.cached_sel(&s_commit, 'commit'))
}

pub fn ca_transaction_t.flush() {
    objc.msg0<void>(ca_transaction_t.class(), objc.cached_sel(&s_flush, 'flush'))
}

pub fn ca_transaction_t.lock() {
    objc.msg0<void>(ca_transaction_t.class(), objc.cached_sel(&s_lock, 'lock'))
}

pub fn ca_transaction_t.unlock() {
    objc.msg0<void>(ca_transaction_t.class(), objc.cached_sel(&s_unlock, 'unlock'))
}

pub fn ca_transaction_t.animation_duration():f64 {
    return objc.msg0<f64>(ca_transaction_t.class(), objc.cached_sel(&s_animationDuration, 'animationDuration'))
}

pub fn ca_transaction_t.set_animation_duration(f64 dur) {
    objc.msg1<void, f64>(ca_transaction_t.class(), objc.cached_sel(&s_setAnimationDuration_, 'setAnimationDuration:'), dur)
}

pub fn ca_transaction_t.animation_timing_function():ca_media_timing_function_t {
    return objc.msg0<ca_media_timing_function_t>(ca_transaction_t.class(), objc.cached_sel(&s_animationTimingFunction, 'animationTimingFunction'))
}

pub fn ca_transaction_t.set_animation_timing_function(ca_media_timing_function_t function) {
    objc.msg1<void, ca_media_timing_function_t>(ca_transaction_t.class(), objc.cached_sel(&s_setAnimationTimingFunction_, 'setAnimationTimingFunction:'), function)
}

pub fn ca_transaction_t.disable_actions():bool {
    return objc.msg0<bool>(ca_transaction_t.class(), objc.cached_sel(&s_disableActions, 'disableActions'))
}

pub fn ca_transaction_t.set_disable_actions(bool flag) {
    objc.msg1<void, bool>(ca_transaction_t.class(), objc.cached_sel(&s_setDisableActions_, 'setDisableActions:'), flag)
}

pub fn ca_transaction_t.completion_block():anyptr {
    return objc.msg0<anyptr>(ca_transaction_t.class(), objc.cached_sel(&s_completionBlock, 'completionBlock'))
}

pub fn ca_transaction_t.set_completion_block(fn():void block) {
    var block_block = objc.block0(block, block)
    objc.msg1<void, anyptr>(ca_transaction_t.class(), objc.cached_sel(&s_setCompletionBlock_, 'setCompletionBlock:'), &block_block as anyptr)
}

pub fn ca_transaction_t.value_for_key(foundation.ns_string_t key):anyptr {
    return objc.msg1<anyptr, foundation.ns_string_t>(ca_transaction_t.class(), objc.cached_sel(&s_valueForKey_, 'valueForKey:'), key)
}

pub fn ca_transaction_t.set_value_for_key(anyptr an_object, foundation.ns_string_t key) {
    objc.msg2<void, anyptr, foundation.ns_string_t>(ca_transaction_t.class(), objc.cached_sel(&s_setValue_forKey_, 'setValue:forKey:'), an_object, key)
}

// CATransformLayer
anyptr c_ca_transform_layer_t = null

pub fn ca_transform_layer_t.class():anyptr { return objc.cached_class(&c_ca_transform_layer_t, LIBRARY, 'CATransformLayer') }

pub fn ca_transform_layer_t.alloc():ca_transform_layer_t {
    return objc.msg0<ca_transform_layer_t>(ca_transform_layer_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_transform_layer_t.new():ca_transform_layer_t {
    return objc.msg0<ca_transform_layer_t>(ca_transform_layer_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_transform_layer_t.init(self):ca_transform_layer_t {
    return objc.msg0<ca_transform_layer_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

// CAValueFunction
anyptr c_ca_value_function_t = null

pub fn ca_value_function_t.class():anyptr { return objc.cached_class(&c_ca_value_function_t, LIBRARY, 'CAValueFunction') }

pub fn ca_value_function_t.alloc():ca_value_function_t {
    return objc.msg0<ca_value_function_t>(ca_value_function_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ca_value_function_t.new():ca_value_function_t {
    return objc.msg0<ca_value_function_t>(ca_value_function_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ca_value_function_t.init(self):ca_value_function_t {
    return objc.msg0<ca_value_function_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ca_value_function_t.name(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_name, 'name'))
}

pub fn ca_value_function_t.function_with_name(foundation.ns_string_t name):ca_value_function_t {
    return objc.msg1<ca_value_function_t, foundation.ns_string_t>(ca_value_function_t.class(), objc.cached_sel(&s_functionWithName_, 'functionWithName:'), name)
}

pub fn ns_value_t.ca_transform3d_value(self):ca_transform3d_t {
    return objc.msg0<ca_transform3d_t>(self as anyptr, objc.cached_sel(&s_CATransform3DValue, 'CATransform3DValue'))
}

pub fn ns_value_t.value_with_ca_transform3d(ca_transform3d_t t):foundation.ns_value_t {
    return objc.msg1<foundation.ns_value_t, ca_transform3d_t>(foundation.ns_value_t.class(), objc.cached_sel(&s_valueWithCATransform3D_, 'valueWithCATransform3D:'), t)
}

pub fn ca_layer_t.constraints(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_constraints, 'constraints'))
}

pub fn ca_layer_t.set_constraints(self, foundation.ns_array_t constraints) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setConstraints_, 'setConstraints:'), constraints)
}

pub fn ca_layer_t.add_constraint(self, ca_constraint_t c) {
    objc.msg1<void, ca_constraint_t>(self as anyptr, objc.cached_sel(&s_addConstraint_, 'addConstraint:'), c)
}

pub fn ca_layer_t.layer_with_remote_client_id(u32 client_id):ca_layer_t {
    return objc.msg1<ca_layer_t, u32>(ca_layer_t.class(), objc.cached_sel(&s_layerWithRemoteClientId_, 'layerWithRemoteClientId:'), client_id)
}

pub fn ca_layer_t.visible_rect(self):objc.rect_t {
    return objc.msg0<objc.rect_t>(self as anyptr, objc.cached_sel(&s_visibleRect, 'visibleRect'))
}

pub fn ca_layer_t.scroll_point(self, objc.point_t p) {
    objc.msg1<void, objc.point_t>(self as anyptr, objc.cached_sel(&s_scrollPoint_, 'scrollPoint:'), p)
}

pub fn ca_layer_t.scroll_rect_to_visible(self, objc.rect_t r) {
    objc.msg1<void, objc.rect_t>(self as anyptr, objc.cached_sel(&s_scrollRectToVisible_, 'scrollRectToVisible:'), r)
}

// the protocol CAMediaTiming

pub fn ca_media_timing_t.begin_time(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_beginTime, 'beginTime'))
}

pub fn ca_media_timing_t.impl_begin_time(objc.new_class_t cls, fn(anyptr, objc.sel_t):f64 code) {
    cls.of_protocol('CAMediaTiming', 'beginTime', true, code as anyptr)
}

pub fn ca_media_timing_t.set_begin_time(self, f64 begin_time) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setBeginTime_, 'setBeginTime:'), begin_time)
}

pub fn ca_media_timing_t.duration(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_duration, 'duration'))
}

pub fn ca_media_timing_t.impl_duration(objc.new_class_t cls, fn(anyptr, objc.sel_t):f64 code) {
    cls.of_protocol('CAMediaTiming', 'duration', true, code as anyptr)
}

pub fn ca_media_timing_t.set_duration(self, f64 duration) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setDuration_, 'setDuration:'), duration)
}

pub fn ca_media_timing_t.speed(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_speed, 'speed'))
}

pub fn ca_media_timing_t.impl_speed(objc.new_class_t cls, fn(anyptr, objc.sel_t):f32 code) {
    cls.of_protocol('CAMediaTiming', 'speed', true, code as anyptr)
}

pub fn ca_media_timing_t.set_speed(self, f32 speed) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setSpeed_, 'setSpeed:'), speed)
}

pub fn ca_media_timing_t.time_offset(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_timeOffset, 'timeOffset'))
}

pub fn ca_media_timing_t.impl_time_offset(objc.new_class_t cls, fn(anyptr, objc.sel_t):f64 code) {
    cls.of_protocol('CAMediaTiming', 'timeOffset', true, code as anyptr)
}

pub fn ca_media_timing_t.set_time_offset(self, f64 time_offset) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setTimeOffset_, 'setTimeOffset:'), time_offset)
}

pub fn ca_media_timing_t.repeat_count(self):f32 {
    return objc.msg0<f32>(self as anyptr, objc.cached_sel(&s_repeatCount, 'repeatCount'))
}

pub fn ca_media_timing_t.impl_repeat_count(objc.new_class_t cls, fn(anyptr, objc.sel_t):f32 code) {
    cls.of_protocol('CAMediaTiming', 'repeatCount', true, code as anyptr)
}

pub fn ca_media_timing_t.set_repeat_count(self, f32 repeat_count) {
    objc.msg1<void, f32>(self as anyptr, objc.cached_sel(&s_setRepeatCount_, 'setRepeatCount:'), repeat_count)
}

pub fn ca_media_timing_t.repeat_duration(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_repeatDuration, 'repeatDuration'))
}

pub fn ca_media_timing_t.impl_repeat_duration(objc.new_class_t cls, fn(anyptr, objc.sel_t):f64 code) {
    cls.of_protocol('CAMediaTiming', 'repeatDuration', true, code as anyptr)
}

pub fn ca_media_timing_t.set_repeat_duration(self, f64 repeat_duration) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setRepeatDuration_, 'setRepeatDuration:'), repeat_duration)
}

pub fn ca_media_timing_t.autoreverses(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_autoreverses, 'autoreverses'))
}

pub fn ca_media_timing_t.impl_autoreverses(objc.new_class_t cls, fn(anyptr, objc.sel_t):bool code) {
    cls.of_protocol('CAMediaTiming', 'autoreverses', true, code as anyptr)
}

pub fn ca_media_timing_t.set_autoreverses(self, bool autoreverses) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setAutoreverses_, 'setAutoreverses:'), autoreverses)
}

pub fn ca_media_timing_t.fill_mode(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_fillMode, 'fillMode'))
}

pub fn ca_media_timing_t.impl_fill_mode(objc.new_class_t cls, fn(anyptr, objc.sel_t):foundation.ns_string_t code) {
    cls.of_protocol('CAMediaTiming', 'fillMode', true, code as anyptr)
}

pub fn ca_media_timing_t.set_fill_mode(self, foundation.ns_string_t fill_mode) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setFillMode_, 'setFillMode:'), fill_mode)
}

// the protocol CALayoutManager

pub fn ca_layout_manager_t.preferred_size_of_layer(self, ca_layer_t layer):objc.size_t {
    return objc.msg1<objc.size_t, ca_layer_t>(self as anyptr, objc.cached_sel(&s_preferredSizeOfLayer_, 'preferredSizeOfLayer:'), layer)
}

pub fn ca_layout_manager_t.impl_preferred_size_of_layer(objc.new_class_t cls, fn(anyptr, objc.sel_t, ca_layer_t):objc.size_t code) {
    cls.of_protocol('CALayoutManager', 'preferredSizeOfLayer:', false, code as anyptr)
}

pub fn ca_layout_manager_t.invalidate_layout_of_layer(self, ca_layer_t layer) {
    objc.msg1<void, ca_layer_t>(self as anyptr, objc.cached_sel(&s_invalidateLayoutOfLayer_, 'invalidateLayoutOfLayer:'), layer)
}

pub fn ca_layout_manager_t.impl_invalidate_layout_of_layer(objc.new_class_t cls, fn(anyptr, objc.sel_t, ca_layer_t):void code) {
    cls.of_protocol('CALayoutManager', 'invalidateLayoutOfLayer:', false, code as anyptr)
}

pub fn ca_layout_manager_t.layout_sublayers_of_layer(self, ca_layer_t layer) {
    objc.msg1<void, ca_layer_t>(self as anyptr, objc.cached_sel(&s_layoutSublayersOfLayer_, 'layoutSublayersOfLayer:'), layer)
}

pub fn ca_layout_manager_t.impl_layout_sublayers_of_layer(objc.new_class_t cls, fn(anyptr, objc.sel_t, ca_layer_t):void code) {
    cls.of_protocol('CALayoutManager', 'layoutSublayersOfLayer:', false, code as anyptr)
}

// the protocol CAAction

pub fn ca_action_t.run_action_for_key_object_arguments(self, foundation.ns_string_t event, anyptr an_object, foundation.ns_dictionary_t dict) {
    objc.msg3<void, foundation.ns_string_t, anyptr, foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_runActionForKey_object_arguments_, 'runActionForKey:object:arguments:'), event, an_object, dict)
}

pub fn ca_action_t.impl_run_action_for_key_object_arguments(objc.new_class_t cls, fn(anyptr, objc.sel_t, foundation.ns_string_t, anyptr, foundation.ns_dictionary_t):void code) {
    cls.of_protocol('CAAction', 'runActionForKey:object:arguments:', true, code as anyptr)
}

// the protocol CALayerDelegate

pub fn ca_layer_delegate_t.display_layer(self, ca_layer_t layer) {
    objc.msg1<void, ca_layer_t>(self as anyptr, objc.cached_sel(&s_displayLayer_, 'displayLayer:'), layer)
}

pub fn ca_layer_delegate_t.impl_display_layer(objc.new_class_t cls, fn(anyptr, objc.sel_t, ca_layer_t):void code) {
    cls.of_protocol('CALayerDelegate', 'displayLayer:', false, code as anyptr)
}

pub fn ca_layer_delegate_t.draw_layer_in_context(self, ca_layer_t layer, core_graphics.cg_context_t ctx) {
    objc.msg2<void, ca_layer_t, core_graphics.cg_context_t>(self as anyptr, objc.cached_sel(&s_drawLayer_inContext_, 'drawLayer:inContext:'), layer, ctx)
}

pub fn ca_layer_delegate_t.impl_draw_layer_in_context(objc.new_class_t cls, fn(anyptr, objc.sel_t, ca_layer_t, core_graphics.cg_context_t):void code) {
    cls.of_protocol('CALayerDelegate', 'drawLayer:inContext:', false, code as anyptr)
}

pub fn ca_layer_delegate_t.layer_will_draw(self, ca_layer_t layer) {
    objc.msg1<void, ca_layer_t>(self as anyptr, objc.cached_sel(&s_layerWillDraw_, 'layerWillDraw:'), layer)
}

pub fn ca_layer_delegate_t.impl_layer_will_draw(objc.new_class_t cls, fn(anyptr, objc.sel_t, ca_layer_t):void code) {
    cls.of_protocol('CALayerDelegate', 'layerWillDraw:', false, code as anyptr)
}

pub fn ca_layer_delegate_t.layout_sublayers_of_layer(self, ca_layer_t layer) {
    objc.msg1<void, ca_layer_t>(self as anyptr, objc.cached_sel(&s_layoutSublayersOfLayer_, 'layoutSublayersOfLayer:'), layer)
}

pub fn ca_layer_delegate_t.impl_layout_sublayers_of_layer(objc.new_class_t cls, fn(anyptr, objc.sel_t, ca_layer_t):void code) {
    cls.of_protocol('CALayerDelegate', 'layoutSublayersOfLayer:', false, code as anyptr)
}

pub fn ca_layer_delegate_t.action_for_layer_for_key(self, ca_layer_t layer, foundation.ns_string_t event):anyptr {
    return objc.msg2<anyptr, ca_layer_t, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_actionForLayer_forKey_, 'actionForLayer:forKey:'), layer, event)
}

pub fn ca_layer_delegate_t.impl_action_for_layer_for_key(objc.new_class_t cls, fn(anyptr, objc.sel_t, ca_layer_t, foundation.ns_string_t):anyptr code) {
    cls.of_protocol('CALayerDelegate', 'actionForLayer:forKey:', false, code as anyptr)
}

// the protocol CAAnimationDelegate

pub fn ca_animation_delegate_t.animation_did_start(self, ca_animation_t anim) {
    objc.msg1<void, ca_animation_t>(self as anyptr, objc.cached_sel(&s_animationDidStart_, 'animationDidStart:'), anim)
}

pub fn ca_animation_delegate_t.impl_animation_did_start(objc.new_class_t cls, fn(anyptr, objc.sel_t, ca_animation_t):void code) {
    cls.of_protocol('CAAnimationDelegate', 'animationDidStart:', false, code as anyptr)
}

pub fn ca_animation_delegate_t.animation_did_stop_finished(self, ca_animation_t anim, bool flag) {
    objc.msg2<void, ca_animation_t, bool>(self as anyptr, objc.cached_sel(&s_animationDidStop_finished_, 'animationDidStop:finished:'), anim, flag)
}

pub fn ca_animation_delegate_t.impl_animation_did_stop_finished(objc.new_class_t cls, fn(anyptr, objc.sel_t, ca_animation_t, bool):void code) {
    cls.of_protocol('CAAnimationDelegate', 'animationDidStop:finished:', false, code as anyptr)
}

// the protocol CAMetalDrawable

pub fn ca_metal_drawable_t.texture(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_texture, 'texture'))
}

pub fn ca_metal_drawable_t.impl_texture(objc.new_class_t cls, fn(anyptr, objc.sel_t):anyptr code) {
    cls.of_protocol('CAMetalDrawable', 'texture', true, code as anyptr)
}

pub fn ca_metal_drawable_t.layer(self):ca_metal_layer_t {
    return objc.msg0<ca_metal_layer_t>(self as anyptr, objc.cached_sel(&s_layer, 'layer'))
}

pub fn ca_metal_drawable_t.impl_layer(objc.new_class_t cls, fn(anyptr, objc.sel_t):ca_metal_layer_t code) {
    cls.of_protocol('CAMetalDrawable', 'layer', true, code as anyptr)
}

// the protocol CAMetalDisplayLinkDelegate, macOS 14

pub fn ca_metal_display_link_delegate_t.metal_display_link_needs_update(self, ca_metal_display_link_t link, ca_metal_display_link_update_t update) { // macOS 14
    objc.msg2<void, ca_metal_display_link_t, ca_metal_display_link_update_t>(self as anyptr, objc.cached_sel(&s_metalDisplayLink_needsUpdate_, 'metalDisplayLink:needsUpdate:'), link, update)
}

pub fn ca_metal_display_link_delegate_t.impl_metal_display_link_needs_update(objc.new_class_t cls, fn(anyptr, objc.sel_t, ca_metal_display_link_t, ca_metal_display_link_update_t):void code) { // macOS 14
    cls.of_protocol('CAMetalDisplayLinkDelegate', 'metalDisplayLink:needsUpdate:', true, code as anyptr)
}

anyptr g_CACurrentMediaTime = null

pub fn ca_current_media_time():f64 {
    objc.cached_symbol(&g_CACurrentMediaTime, LIBRARY, 'CACurrentMediaTime')
    var call = (&g_CACurrentMediaTime as anyptr) as fn():f64
    return call()
}

anyptr g_CATransform3DIdentity = null

pub fn ca_transform3d_identity():ca_transform3d_t {
    return *(objc.cached_symbol(&g_CATransform3DIdentity, LIBRARY, 'CATransform3DIdentity') as ptr<ca_transform3d_t>)
}

anyptr g_CATransform3DIsIdentity = null

pub fn ca_transform3d_is_identity(ca_transform3d_t t):bool {
    objc.cached_symbol(&g_CATransform3DIsIdentity, LIBRARY, 'CATransform3DIsIdentity')
    var call = (&g_CATransform3DIsIdentity as anyptr) as fn(ca_transform3d_t):bool
    return call(t)
}

anyptr g_CATransform3DEqualToTransform = null

pub fn ca_transform3d_equal_to_transform(ca_transform3d_t a, ca_transform3d_t b):bool {
    objc.cached_symbol(&g_CATransform3DEqualToTransform, LIBRARY, 'CATransform3DEqualToTransform')
    var call = (&g_CATransform3DEqualToTransform as anyptr) as fn(ca_transform3d_t, ca_transform3d_t):bool
    return call(a, b)
}

anyptr g_CATransform3DMakeTranslation = null

pub fn ca_transform3d_make_translation(f64 tx, f64 ty, f64 tz):ca_transform3d_t {
    objc.cached_symbol(&g_CATransform3DMakeTranslation, LIBRARY, 'CATransform3DMakeTranslation')
    var call = (&g_CATransform3DMakeTranslation as anyptr) as fn(f64, f64, f64):ca_transform3d_t
    return call(tx, ty, tz)
}

anyptr g_CATransform3DMakeScale = null

pub fn ca_transform3d_make_scale(f64 sx, f64 sy, f64 sz):ca_transform3d_t {
    objc.cached_symbol(&g_CATransform3DMakeScale, LIBRARY, 'CATransform3DMakeScale')
    var call = (&g_CATransform3DMakeScale as anyptr) as fn(f64, f64, f64):ca_transform3d_t
    return call(sx, sy, sz)
}

anyptr g_CATransform3DMakeRotation = null

pub fn ca_transform3d_make_rotation(f64 angle, f64 x, f64 y, f64 z):ca_transform3d_t {
    objc.cached_symbol(&g_CATransform3DMakeRotation, LIBRARY, 'CATransform3DMakeRotation')
    var call = (&g_CATransform3DMakeRotation as anyptr) as fn(f64, f64, f64, f64):ca_transform3d_t
    return call(angle, x, y, z)
}

anyptr g_CATransform3DTranslate = null

pub fn ca_transform3d_translate(ca_transform3d_t t, f64 tx, f64 ty, f64 tz):ca_transform3d_t {
    objc.cached_symbol(&g_CATransform3DTranslate, LIBRARY, 'CATransform3DTranslate')
    var call = (&g_CATransform3DTranslate as anyptr) as fn(ca_transform3d_t, f64, f64, f64):ca_transform3d_t
    return call(t, tx, ty, tz)
}

anyptr g_CATransform3DScale = null

pub fn ca_transform3d_scale(ca_transform3d_t t, f64 sx, f64 sy, f64 sz):ca_transform3d_t {
    objc.cached_symbol(&g_CATransform3DScale, LIBRARY, 'CATransform3DScale')
    var call = (&g_CATransform3DScale as anyptr) as fn(ca_transform3d_t, f64, f64, f64):ca_transform3d_t
    return call(t, sx, sy, sz)
}

anyptr g_CATransform3DRotate = null

pub fn ca_transform3d_rotate(ca_transform3d_t t, f64 angle, f64 x, f64 y, f64 z):ca_transform3d_t {
    objc.cached_symbol(&g_CATransform3DRotate, LIBRARY, 'CATransform3DRotate')
    var call = (&g_CATransform3DRotate as anyptr) as fn(ca_transform3d_t, f64, f64, f64, f64):ca_transform3d_t
    return call(t, angle, x, y, z)
}

anyptr g_CATransform3DConcat = null

pub fn ca_transform3d_concat(ca_transform3d_t a, ca_transform3d_t b):ca_transform3d_t {
    objc.cached_symbol(&g_CATransform3DConcat, LIBRARY, 'CATransform3DConcat')
    var call = (&g_CATransform3DConcat as anyptr) as fn(ca_transform3d_t, ca_transform3d_t):ca_transform3d_t
    return call(a, b)
}

anyptr g_CATransform3DInvert = null

pub fn ca_transform3d_invert(ca_transform3d_t t):ca_transform3d_t {
    objc.cached_symbol(&g_CATransform3DInvert, LIBRARY, 'CATransform3DInvert')
    var call = (&g_CATransform3DInvert as anyptr) as fn(ca_transform3d_t):ca_transform3d_t
    return call(t)
}

anyptr g_CATransform3DMakeAffineTransform = null

pub fn ca_transform3d_make_affine_transform(core_foundation.cg_affine_transform_t m):ca_transform3d_t {
    objc.cached_symbol(&g_CATransform3DMakeAffineTransform, LIBRARY, 'CATransform3DMakeAffineTransform')
    var call = (&g_CATransform3DMakeAffineTransform as anyptr) as fn(core_foundation.cg_affine_transform_t):ca_transform3d_t
    return call(m)
}

anyptr g_CATransform3DIsAffine = null

pub fn ca_transform3d_is_affine(ca_transform3d_t t):bool {
    objc.cached_symbol(&g_CATransform3DIsAffine, LIBRARY, 'CATransform3DIsAffine')
    var call = (&g_CATransform3DIsAffine as anyptr) as fn(ca_transform3d_t):bool
    return call(t)
}

anyptr g_CATransform3DGetAffineTransform = null

pub fn ca_transform3d_get_affine_transform(ca_transform3d_t t):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CATransform3DGetAffineTransform, LIBRARY, 'CATransform3DGetAffineTransform')
    var call = (&g_CATransform3DGetAffineTransform as anyptr) as fn(ca_transform3d_t):core_foundation.cg_affine_transform_t
    return call(t)
}

anyptr g_kCAFillModeForwards = null

pub fn ca_fill_mode_forwards():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAFillModeForwards, LIBRARY, 'kCAFillModeForwards') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAFillModeBackwards = null

pub fn ca_fill_mode_backwards():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAFillModeBackwards, LIBRARY, 'kCAFillModeBackwards') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAFillModeBoth = null

pub fn ca_fill_mode_both():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAFillModeBoth, LIBRARY, 'kCAFillModeBoth') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAFillModeRemoved = null

pub fn ca_fill_mode_removed():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAFillModeRemoved, LIBRARY, 'kCAFillModeRemoved') as ptr<foundation.ns_string_t>)
}

anyptr g_CAToneMapModeAutomatic = null

pub fn ca_tone_map_mode_automatic():foundation.ns_string_t { // macOS 15
    return *(objc.cached_symbol(&g_CAToneMapModeAutomatic, LIBRARY, 'CAToneMapModeAutomatic') as ptr<foundation.ns_string_t>)
}

anyptr g_CAToneMapModeNever = null

pub fn ca_tone_map_mode_never():foundation.ns_string_t { // macOS 15
    return *(objc.cached_symbol(&g_CAToneMapModeNever, LIBRARY, 'CAToneMapModeNever') as ptr<foundation.ns_string_t>)
}

anyptr g_CAToneMapModeIfSupported = null

pub fn ca_tone_map_mode_if_supported():foundation.ns_string_t { // macOS 15
    return *(objc.cached_symbol(&g_CAToneMapModeIfSupported, LIBRARY, 'CAToneMapModeIfSupported') as ptr<foundation.ns_string_t>)
}

anyptr g_CADynamicRangeAutomatic = null

pub fn ca_dynamic_range_automatic():foundation.ns_string_t { // macOS 26
    return *(objc.cached_symbol(&g_CADynamicRangeAutomatic, LIBRARY, 'CADynamicRangeAutomatic') as ptr<foundation.ns_string_t>)
}

anyptr g_CADynamicRangeStandard = null

pub fn ca_dynamic_range_standard():foundation.ns_string_t { // macOS 26
    return *(objc.cached_symbol(&g_CADynamicRangeStandard, LIBRARY, 'CADynamicRangeStandard') as ptr<foundation.ns_string_t>)
}

anyptr g_CADynamicRangeConstrainedHigh = null

pub fn ca_dynamic_range_constrained_high():foundation.ns_string_t { // macOS 26
    return *(objc.cached_symbol(&g_CADynamicRangeConstrainedHigh, LIBRARY, 'CADynamicRangeConstrainedHigh') as ptr<foundation.ns_string_t>)
}

anyptr g_CADynamicRangeHigh = null

pub fn ca_dynamic_range_high():foundation.ns_string_t { // macOS 26
    return *(objc.cached_symbol(&g_CADynamicRangeHigh, LIBRARY, 'CADynamicRangeHigh') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityCenter = null

pub fn ca_gravity_center():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityCenter, LIBRARY, 'kCAGravityCenter') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityTop = null

pub fn ca_gravity_top():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityTop, LIBRARY, 'kCAGravityTop') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityBottom = null

pub fn ca_gravity_bottom():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityBottom, LIBRARY, 'kCAGravityBottom') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityLeft = null

pub fn ca_gravity_left():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityLeft, LIBRARY, 'kCAGravityLeft') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityRight = null

pub fn ca_gravity_right():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityRight, LIBRARY, 'kCAGravityRight') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityTopLeft = null

pub fn ca_gravity_top_left():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityTopLeft, LIBRARY, 'kCAGravityTopLeft') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityTopRight = null

pub fn ca_gravity_top_right():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityTopRight, LIBRARY, 'kCAGravityTopRight') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityBottomLeft = null

pub fn ca_gravity_bottom_left():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityBottomLeft, LIBRARY, 'kCAGravityBottomLeft') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityBottomRight = null

pub fn ca_gravity_bottom_right():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityBottomRight, LIBRARY, 'kCAGravityBottomRight') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityResize = null

pub fn ca_gravity_resize():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityResize, LIBRARY, 'kCAGravityResize') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityResizeAspect = null

pub fn ca_gravity_resize_aspect():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityResizeAspect, LIBRARY, 'kCAGravityResizeAspect') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGravityResizeAspectFill = null

pub fn ca_gravity_resize_aspect_fill():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGravityResizeAspectFill, LIBRARY, 'kCAGravityResizeAspectFill') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAContentsFormatRGBA8Uint = null

pub fn ca_contents_format_rgba8_uint():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAContentsFormatRGBA8Uint, LIBRARY, 'kCAContentsFormatRGBA8Uint') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAContentsFormatRGBA16Float = null

pub fn ca_contents_format_rgba16_float():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAContentsFormatRGBA16Float, LIBRARY, 'kCAContentsFormatRGBA16Float') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAContentsFormatGray8Uint = null

pub fn ca_contents_format_gray8_uint():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAContentsFormatGray8Uint, LIBRARY, 'kCAContentsFormatGray8Uint') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAContentsFormatAutomatic = null

pub fn ca_contents_format_automatic():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAContentsFormatAutomatic, LIBRARY, 'kCAContentsFormatAutomatic') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAFilterNearest = null

pub fn ca_filter_nearest():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAFilterNearest, LIBRARY, 'kCAFilterNearest') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAFilterLinear = null

pub fn ca_filter_linear():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAFilterLinear, LIBRARY, 'kCAFilterLinear') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAFilterTrilinear = null

pub fn ca_filter_trilinear():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAFilterTrilinear, LIBRARY, 'kCAFilterTrilinear') as ptr<foundation.ns_string_t>)
}

anyptr g_kCACornerCurveCircular = null

pub fn ca_corner_curve_circular():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCACornerCurveCircular, LIBRARY, 'kCACornerCurveCircular') as ptr<foundation.ns_string_t>)
}

anyptr g_kCACornerCurveContinuous = null

pub fn ca_corner_curve_continuous():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCACornerCurveContinuous, LIBRARY, 'kCACornerCurveContinuous') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAOnOrderIn = null

pub fn ca_on_order_in():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAOnOrderIn, LIBRARY, 'kCAOnOrderIn') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAOnOrderOut = null

pub fn ca_on_order_out():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAOnOrderOut, LIBRARY, 'kCAOnOrderOut') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransition = null

pub fn ca_transition():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransition, LIBRARY, 'kCATransition') as ptr<foundation.ns_string_t>)
}

anyptr g_CAFrameRateRangeDefault = null

pub fn ca_frame_rate_range_default():ca_frame_rate_range_t { // macOS 12
    return *(objc.cached_symbol(&g_CAFrameRateRangeDefault, LIBRARY, 'CAFrameRateRangeDefault') as ptr<ca_frame_rate_range_t>)
}

anyptr g_CAFrameRateRangeMake = null

pub fn ca_frame_rate_range_make(f32 minimum, f32 maximum, f32 preferred):ca_frame_rate_range_t { // macOS 12
    objc.cached_symbol(&g_CAFrameRateRangeMake, LIBRARY, 'CAFrameRateRangeMake')
    var call = (&g_CAFrameRateRangeMake as anyptr) as fn(f32, f32, f32):ca_frame_rate_range_t
    return call(minimum, maximum, preferred)
}

anyptr g_CAFrameRateRangeIsEqualToRange = null

pub fn ca_frame_rate_range_is_equal_to_range(ca_frame_rate_range_t range, ca_frame_rate_range_t other):bool { // macOS 12
    objc.cached_symbol(&g_CAFrameRateRangeIsEqualToRange, LIBRARY, 'CAFrameRateRangeIsEqualToRange')
    var call = (&g_CAFrameRateRangeIsEqualToRange as anyptr) as fn(ca_frame_rate_range_t, ca_frame_rate_range_t):bool
    return call(range, other)
}

anyptr g_kCAAnimationLinear = null

pub fn ca_animation_linear():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAnimationLinear, LIBRARY, 'kCAAnimationLinear') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAAnimationDiscrete = null

pub fn ca_animation_discrete():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAnimationDiscrete, LIBRARY, 'kCAAnimationDiscrete') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAAnimationPaced = null

pub fn ca_animation_paced():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAnimationPaced, LIBRARY, 'kCAAnimationPaced') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAAnimationCubic = null

pub fn ca_animation_cubic():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAnimationCubic, LIBRARY, 'kCAAnimationCubic') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAAnimationCubicPaced = null

pub fn ca_animation_cubic_paced():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAnimationCubicPaced, LIBRARY, 'kCAAnimationCubicPaced') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAAnimationRotateAuto = null

pub fn ca_animation_rotate_auto():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAnimationRotateAuto, LIBRARY, 'kCAAnimationRotateAuto') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAAnimationRotateAutoReverse = null

pub fn ca_animation_rotate_auto_reverse():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAnimationRotateAutoReverse, LIBRARY, 'kCAAnimationRotateAutoReverse') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransitionFade = null

pub fn ca_transition_fade():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransitionFade, LIBRARY, 'kCATransitionFade') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransitionMoveIn = null

pub fn ca_transition_move_in():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransitionMoveIn, LIBRARY, 'kCATransitionMoveIn') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransitionPush = null

pub fn ca_transition_push():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransitionPush, LIBRARY, 'kCATransitionPush') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransitionReveal = null

pub fn ca_transition_reveal():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransitionReveal, LIBRARY, 'kCATransitionReveal') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransitionFromRight = null

pub fn ca_transition_from_right():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransitionFromRight, LIBRARY, 'kCATransitionFromRight') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransitionFromLeft = null

pub fn ca_transition_from_left():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransitionFromLeft, LIBRARY, 'kCATransitionFromLeft') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransitionFromTop = null

pub fn ca_transition_from_top():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransitionFromTop, LIBRARY, 'kCATransitionFromTop') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransitionFromBottom = null

pub fn ca_transition_from_bottom():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransitionFromBottom, LIBRARY, 'kCATransitionFromBottom') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerPoint = null

pub fn ca_emitter_layer_point():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerPoint, LIBRARY, 'kCAEmitterLayerPoint') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerLine = null

pub fn ca_emitter_layer_line():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerLine, LIBRARY, 'kCAEmitterLayerLine') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerRectangle = null

pub fn ca_emitter_layer_rectangle():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerRectangle, LIBRARY, 'kCAEmitterLayerRectangle') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerCuboid = null

pub fn ca_emitter_layer_cuboid():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerCuboid, LIBRARY, 'kCAEmitterLayerCuboid') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerCircle = null

pub fn ca_emitter_layer_circle():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerCircle, LIBRARY, 'kCAEmitterLayerCircle') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerSphere = null

pub fn ca_emitter_layer_sphere():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerSphere, LIBRARY, 'kCAEmitterLayerSphere') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerPoints = null

pub fn ca_emitter_layer_points():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerPoints, LIBRARY, 'kCAEmitterLayerPoints') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerOutline = null

pub fn ca_emitter_layer_outline():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerOutline, LIBRARY, 'kCAEmitterLayerOutline') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerSurface = null

pub fn ca_emitter_layer_surface():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerSurface, LIBRARY, 'kCAEmitterLayerSurface') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerVolume = null

pub fn ca_emitter_layer_volume():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerVolume, LIBRARY, 'kCAEmitterLayerVolume') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerUnordered = null

pub fn ca_emitter_layer_unordered():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerUnordered, LIBRARY, 'kCAEmitterLayerUnordered') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerOldestFirst = null

pub fn ca_emitter_layer_oldest_first():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerOldestFirst, LIBRARY, 'kCAEmitterLayerOldestFirst') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerOldestLast = null

pub fn ca_emitter_layer_oldest_last():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerOldestLast, LIBRARY, 'kCAEmitterLayerOldestLast') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerBackToFront = null

pub fn ca_emitter_layer_back_to_front():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerBackToFront, LIBRARY, 'kCAEmitterLayerBackToFront') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAEmitterLayerAdditive = null

pub fn ca_emitter_layer_additive():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAEmitterLayerAdditive, LIBRARY, 'kCAEmitterLayerAdditive') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAMediaTimingFunctionLinear = null

pub fn ca_media_timing_function_linear():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAMediaTimingFunctionLinear, LIBRARY, 'kCAMediaTimingFunctionLinear') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAMediaTimingFunctionEaseIn = null

pub fn ca_media_timing_function_ease_in():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAMediaTimingFunctionEaseIn, LIBRARY, 'kCAMediaTimingFunctionEaseIn') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAMediaTimingFunctionEaseOut = null

pub fn ca_media_timing_function_ease_out():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAMediaTimingFunctionEaseOut, LIBRARY, 'kCAMediaTimingFunctionEaseOut') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAMediaTimingFunctionEaseInEaseOut = null

pub fn ca_media_timing_function_ease_in_ease_out():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAMediaTimingFunctionEaseInEaseOut, LIBRARY, 'kCAMediaTimingFunctionEaseInEaseOut') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAMediaTimingFunctionDefault = null

pub fn ca_media_timing_function_default():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAMediaTimingFunctionDefault, LIBRARY, 'kCAMediaTimingFunctionDefault') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGradientLayerAxial = null

pub fn ca_gradient_layer_axial():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGradientLayerAxial, LIBRARY, 'kCAGradientLayerAxial') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGradientLayerRadial = null

pub fn ca_gradient_layer_radial():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGradientLayerRadial, LIBRARY, 'kCAGradientLayerRadial') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAGradientLayerConic = null

pub fn ca_gradient_layer_conic():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAGradientLayerConic, LIBRARY, 'kCAGradientLayerConic') as ptr<foundation.ns_string_t>)
}

anyptr g_kCARendererColorSpace = null

pub fn ca_renderer_color_space():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCARendererColorSpace, LIBRARY, 'kCARendererColorSpace') as ptr<foundation.ns_string_t>)
}

anyptr g_kCARendererMetalCommandQueue = null

pub fn ca_renderer_metal_command_queue():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCARendererMetalCommandQueue, LIBRARY, 'kCARendererMetalCommandQueue') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAScrollNone = null

pub fn ca_scroll_none():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAScrollNone, LIBRARY, 'kCAScrollNone') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAScrollVertically = null

pub fn ca_scroll_vertically():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAScrollVertically, LIBRARY, 'kCAScrollVertically') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAScrollHorizontally = null

pub fn ca_scroll_horizontally():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAScrollHorizontally, LIBRARY, 'kCAScrollHorizontally') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAScrollBoth = null

pub fn ca_scroll_both():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAScrollBoth, LIBRARY, 'kCAScrollBoth') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAFillRuleNonZero = null

pub fn ca_fill_rule_non_zero():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAFillRuleNonZero, LIBRARY, 'kCAFillRuleNonZero') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAFillRuleEvenOdd = null

pub fn ca_fill_rule_even_odd():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAFillRuleEvenOdd, LIBRARY, 'kCAFillRuleEvenOdd') as ptr<foundation.ns_string_t>)
}

anyptr g_kCALineJoinMiter = null

pub fn ca_line_join_miter():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCALineJoinMiter, LIBRARY, 'kCALineJoinMiter') as ptr<foundation.ns_string_t>)
}

anyptr g_kCALineJoinRound = null

pub fn ca_line_join_round():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCALineJoinRound, LIBRARY, 'kCALineJoinRound') as ptr<foundation.ns_string_t>)
}

anyptr g_kCALineJoinBevel = null

pub fn ca_line_join_bevel():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCALineJoinBevel, LIBRARY, 'kCALineJoinBevel') as ptr<foundation.ns_string_t>)
}

anyptr g_kCALineCapButt = null

pub fn ca_line_cap_butt():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCALineCapButt, LIBRARY, 'kCALineCapButt') as ptr<foundation.ns_string_t>)
}

anyptr g_kCALineCapRound = null

pub fn ca_line_cap_round():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCALineCapRound, LIBRARY, 'kCALineCapRound') as ptr<foundation.ns_string_t>)
}

anyptr g_kCALineCapSquare = null

pub fn ca_line_cap_square():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCALineCapSquare, LIBRARY, 'kCALineCapSquare') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATruncationNone = null

pub fn ca_truncation_none():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATruncationNone, LIBRARY, 'kCATruncationNone') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATruncationStart = null

pub fn ca_truncation_start():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATruncationStart, LIBRARY, 'kCATruncationStart') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATruncationEnd = null

pub fn ca_truncation_end():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATruncationEnd, LIBRARY, 'kCATruncationEnd') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATruncationMiddle = null

pub fn ca_truncation_middle():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATruncationMiddle, LIBRARY, 'kCATruncationMiddle') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAAlignmentNatural = null

pub fn ca_alignment_natural():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAlignmentNatural, LIBRARY, 'kCAAlignmentNatural') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAAlignmentLeft = null

pub fn ca_alignment_left():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAlignmentLeft, LIBRARY, 'kCAAlignmentLeft') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAAlignmentRight = null

pub fn ca_alignment_right():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAlignmentRight, LIBRARY, 'kCAAlignmentRight') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAAlignmentCenter = null

pub fn ca_alignment_center():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAlignmentCenter, LIBRARY, 'kCAAlignmentCenter') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAAlignmentJustified = null

pub fn ca_alignment_justified():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAAlignmentJustified, LIBRARY, 'kCAAlignmentJustified') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransactionAnimationDuration = null

pub fn ca_transaction_animation_duration():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransactionAnimationDuration, LIBRARY, 'kCATransactionAnimationDuration') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransactionDisableActions = null

pub fn ca_transaction_disable_actions():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransactionDisableActions, LIBRARY, 'kCATransactionDisableActions') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransactionAnimationTimingFunction = null

pub fn ca_transaction_animation_timing_function():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransactionAnimationTimingFunction, LIBRARY, 'kCATransactionAnimationTimingFunction') as ptr<foundation.ns_string_t>)
}

anyptr g_kCATransactionCompletionBlock = null

pub fn ca_transaction_completion_block():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCATransactionCompletionBlock, LIBRARY, 'kCATransactionCompletionBlock') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAValueFunctionRotateX = null

pub fn ca_value_function_rotate_x():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAValueFunctionRotateX, LIBRARY, 'kCAValueFunctionRotateX') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAValueFunctionRotateY = null

pub fn ca_value_function_rotate_y():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAValueFunctionRotateY, LIBRARY, 'kCAValueFunctionRotateY') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAValueFunctionRotateZ = null

pub fn ca_value_function_rotate_z():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAValueFunctionRotateZ, LIBRARY, 'kCAValueFunctionRotateZ') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAValueFunctionScale = null

pub fn ca_value_function_scale():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAValueFunctionScale, LIBRARY, 'kCAValueFunctionScale') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAValueFunctionScaleX = null

pub fn ca_value_function_scale_x():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAValueFunctionScaleX, LIBRARY, 'kCAValueFunctionScaleX') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAValueFunctionScaleY = null

pub fn ca_value_function_scale_y():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAValueFunctionScaleY, LIBRARY, 'kCAValueFunctionScaleY') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAValueFunctionScaleZ = null

pub fn ca_value_function_scale_z():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAValueFunctionScaleZ, LIBRARY, 'kCAValueFunctionScaleZ') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAValueFunctionTranslate = null

pub fn ca_value_function_translate():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAValueFunctionTranslate, LIBRARY, 'kCAValueFunctionTranslate') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAValueFunctionTranslateX = null

pub fn ca_value_function_translate_x():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAValueFunctionTranslateX, LIBRARY, 'kCAValueFunctionTranslateX') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAValueFunctionTranslateY = null

pub fn ca_value_function_translate_y():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAValueFunctionTranslateY, LIBRARY, 'kCAValueFunctionTranslateY') as ptr<foundation.ns_string_t>)
}

anyptr g_kCAValueFunctionTranslateZ = null

pub fn ca_value_function_translate_z():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_kCAValueFunctionTranslateZ, LIBRARY, 'kCAValueFunctionTranslateZ') as ptr<foundation.ns_string_t>)
}
