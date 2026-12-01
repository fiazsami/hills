//	Copyright (c) 2006 Chris Kent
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

typedef struct
{
	float x,y,z;
	unsigned int color;
	float u, v;
} SKYDOME_VERTEX;

@interface SkyDome : NSObject
{
	SKYDOME_VERTEX *Vertices;
	int NumVertices;
}

- (void) generateDome;

// The dome as one triangle strip, in the order generateDome wrote it. Both are
// empty until generateDome has run.
- (const SKYDOME_VERTEX *) vertices;
- (int) vertexCount;

@end

// The colour of the sky at a given height up the dome -- a vertex's z, before
// the dome is stood upright. It fades from a pale blue at the rim to a deep
// one 40 units up and keeps going past that, so each channel is clamped to
// [0, 1]: OpenGL clamped a vertex colour before interpolating it, and a
// renderer that does not would draw the top of the sky differently.
void SkyDomeColour(float height, float rgb[3]);
