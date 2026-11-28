#import "GLTFMeshoptSupport.h"
#import <GLTFKit2/GLTFAsset.h>
#include "../../deps/meshoptimizer/meshoptimizer.h"

static BOOL decodeError(NSError **error) {
    if (error) {
        *error = [NSError errorWithDomain:GLTFErrorDomain code:GLTFErrorCodeInvalidGLTF
                                 userInfo:@{ NSLocalizedDescriptionKey : @"Invalid meshopt-compressed buffer view." }];
    }
    return NO;
}

BOOL GLTFMeshoptDecodeBufferView(GLTFBufferView *view, uint8_t *destination, NSError **error) {
    GLTFMeshoptCompression *compression = view.meshoptCompression;
    NSData *data = compression.buffer.data;
    const size_t count = compression.count, stride = compression.stride, length = compression.length;
    if (!destination || !data || !length || compression.offset < 0 ||
        (NSUInteger)compression.offset > data.length || length > data.length - compression.offset ||
        view.length <= 0 || !stride || (size_t)view.length % stride || count != (size_t)view.length / stride) {
        return decodeError(error);
    }
    const uint8_t *source = (const uint8_t *)data.bytes + compression.offset;
    switch (compression.mode) {
        case GLTFMeshoptCompressionModeAttributes:
            if (stride > 256 || stride % 4 || meshopt_decodeVertexBuffer(destination, count, stride, source, length) != 0) {
                return decodeError(error);
            }
            switch (compression.filter) {
                case GLTFMeshoptCompressionFilterNone:
                    return YES;
                case GLTFMeshoptCompressionFilterOctahedral:
                    if (stride != 4 && stride != 8) return decodeError(error);
                    meshopt_decodeFilterOct(destination, count, stride);
                    return YES;
                case GLTFMeshoptCompressionFilterQuaternion:
                    if (stride != 8) return decodeError(error);
                    meshopt_decodeFilterQuat(destination, count, stride);
                    return YES;
                case GLTFMeshoptCompressionFilterExponential:
                    meshopt_decodeFilterExp(destination, count, stride);
                    return YES;
            }
            return decodeError(error);
        case GLTFMeshoptCompressionModeTriangles:
        case GLTFMeshoptCompressionModeIndices:
            if ((stride != 2 && stride != 4) || compression.filter != GLTFMeshoptCompressionFilterNone) {
                return decodeError(error);
            }
            if (compression.mode == GLTFMeshoptCompressionModeTriangles) {
                if (count % 3 || meshopt_decodeIndexBuffer(destination, count, stride, source, length) != 0) {
                    return decodeError(error);
                }
            } else if (meshopt_decodeIndexSequence(destination, count, stride, source, length) != 0) {
                return decodeError(error);
            }
            return YES;
    }
    return decodeError(error);
}
