//	Copyright (c) 2026
//
//	Hills is free software; you can redistribute it and/or modify
//	it under the terms of the GNU General Public License as published by
//	the Free Software Foundation; either version 2 of the License, or
//	(at your option) any later version.
//
//	Hills is distributed in the hope that it will be useful,
//	but WITHOUT ANY WARRANTY; without even the implied warranty of
//	MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//	GNU General Public License for more details.
//
//	You should have received a copy of the GNU General Public License
//	along with Hills; if not, write to the Free Software
//	Foundation, Inc., 51 Franklin St, Fifth Floor, Boston, MA  02110-1301  USA

#import <Cocoa/Cocoa.h>

@class Scene;

// Draws a Scene with OpenGL. The scene, the height field, the sky dome and the
// camera describe what to draw and compute where it goes, and this turns that
// into GL state. Both methods act on whichever OpenGL context is current.
//
// It is the only place the scene is drawn, but not yet the only OpenGL in
// Hills: -[HillsOpenGLView drawRect:] clears the frame itself when rendering
// is switched off, and -[MainController selectFullScreen:] clears on its way
// out of the old full-screen path. Both hosts also own their contexts.
@interface HillsGLRenderer : NSObject

// Sets the viewport and a 30 degree perspective projection to match. Acts at
// once rather than remembering the rectangle, so the right context has to be
// current when it is called.
- (void)setViewportRect:(NSRect)bounds;

// Advances the scene by a frame and draws it.
- (void)renderScene:(Scene *)scene;

@end
