// SPDX-License-Identifier: MIT
#include <VX/vx.h>
#include <VX/vx_khr_nn.h>
#include <VX/vx_khr_import_kernel.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAX_RANK 6
#define CHECK(x) do { if (!(x)) { fprintf(stderr, "%s failed\n", #x); goto done; } } while (0)
#define VALID(handle) ((handle) && vxGetStatus((vx_reference)(handle)) == VX_SUCCESS)
#define META(attr, field) CHECK(vxQueryMetaFormatAttribute(meta, attr, &(field), sizeof(field)) == VX_SUCCESS)

struct tensor {
    vx_tensor handle;
    vx_enum direction;
    vx_size rank, shape[MAX_RANK], stride[MAX_RANK], bytes;
};

static unsigned width(vx_enum type)
{
    switch (type) {
    case VX_TYPE_UINT8: case VX_TYPE_INT8: case VX_TYPE_BOOL8: return 1;
    case VX_TYPE_UINT16: case VX_TYPE_INT16: case VX_TYPE_FLOAT16: case VX_TYPE_BFLOAT16: return 2;
    case VX_TYPE_UINT32: case VX_TYPE_INT32: case VX_TYPE_FLOAT32: return 4;
    case VX_TYPE_UINT64: case VX_TYPE_INT64: case VX_TYPE_FLOAT64: return 8;
    default: return 0;
    }
}

static int layout(struct tensor *t, vx_enum type)
{
    t->bytes = width(type);
    if (!t->bytes || !t->rank || t->rank > MAX_RANK)
        return 0;
    for (vx_size i = 0; i < t->rank; ++i) {
        t->stride[i] = t->bytes;
        if (!t->shape[i] || t->shape[i] > UINT32_MAX || t->shape[i] > SIZE_MAX / t->bytes)
            return 0;
        t->bytes *= t->shape[i];
    }
    return 1;
}

static int bind_tensor(vx_context ctx, vx_kernel kernel, vx_node node, vx_uint32 index, struct tensor *t)
{
    vx_parameter param = vxGetKernelParameterByIndex(kernel, index);
    vx_meta_format meta = NULL;
    vx_tensor_create_params_t spec = {0};
    int ok = 0;
#if !VX_VA40_EXT_SUPPORT
    vx_uint32 sizes[MAX_RANK];
#endif
    CHECK(VALID(param));
    CHECK(vxQueryParameter(param, VX_PARAMETER_DIRECTION, &t->direction, sizeof(t->direction)) == VX_SUCCESS);
    CHECK(t->direction == VX_INPUT || t->direction == VX_OUTPUT);
    CHECK(vxQueryParameter(param, VX_PARAMETER_META_FORMAT, &meta, sizeof(meta)) == VX_SUCCESS && meta);
    META(VX_TENSOR_NUMBER_OF_DIMS, t->rank);
    CHECK(t->rank && t->rank <= MAX_RANK);
    CHECK(vxQueryMetaFormatAttribute(meta, VX_TENSOR_DIMS, t->shape,
                                     t->rank * sizeof(t->shape[0])) == VX_SUCCESS);
    META(VX_TENSOR_DATA_TYPE, spec.data_format);
    META(VX_TENSOR_QUANT_FORMAT, spec.quant_format);
    if (spec.quant_format == VX_QUANT_AFFINE_SCALE) {
        META(VX_TENSOR_SCALE, spec.quant_data.affine.scale);
        META(VX_TENSOR_ZERO_POINT, spec.quant_data.affine.zeroPoint);
    } else if (spec.quant_format == VX_QUANT_DYNAMIC_FIXED_POINT) {
        META(VX_TENSOR_FIXED_POINT_POSITION, spec.quant_data.dfp.fixed_point_pos);
    } else {
        CHECK(spec.quant_format == VX_QUANT_NONE);
    }
    CHECK(layout(t, spec.data_format));
    spec.num_of_dims = t->rank;
#if VX_VA40_EXT_SUPPORT
    spec.sizes = t->shape;
#else
    for (vx_size i = 0; i < t->rank; ++i)
        sizes[i] = t->shape[i];
    spec.sizes = sizes;
#endif
    t->handle = vxCreateTensor2(ctx, &spec, sizeof(spec));
    CHECK(VALID(t->handle));
    CHECK(vxSetParameterByIndex(node, index, (vx_reference)t->handle) == VX_SUCCESS);
    ok = 1;
done:
    if (param)
        vxReleaseParameter(&param);
    return ok;
}

static int transfer(const struct tensor *t, const char *path)
{
    vx_size start[MAX_RANK] = {0};
    int input = t->direction == VX_INPUT;
    void *data = malloc(t->bytes);
    FILE *file = NULL;
    int ok = 0;
    CHECK(data);
    if (input) {
        file = fopen(path, "rb");
        CHECK(file && fread(data, 1, t->bytes, file) == t->bytes);
        CHECK(fgetc(file) == EOF && !ferror(file));
    }
    CHECK(vxCopyTensorPatch(t->handle, t->rank, start, t->shape, t->stride, data,
                            input ? VX_WRITE_ONLY : VX_READ_ONLY, VX_MEMORY_TYPE_HOST) == VX_SUCCESS);
    if (!input) {
        file = fopen(path, "wbx");
        CHECK(file && fwrite(data, 1, t->bytes, file) == t->bytes);
    }
    ok = 1;
done:
    if (file && fclose(file))
        ok = 0;
    if (!ok)
        fprintf(stderr, "Cannot transfer %zu bytes for %s\n", t->bytes, path);
    free(data);
    return ok;
}

int main(int argc, char **argv)
{
    vx_context ctx = NULL;
    vx_kernel kernel = NULL;
    vx_graph graph = NULL;
    vx_node node = NULL;
    vx_uint32 count = 0, inputs = 0, outputs = 0;
    struct tensor *tensors = NULL;
    int rc = 1;

    if (argc == 2 && !strcmp(argv[1], "--self-test")) {
        struct tensor t = {.rank = 3, .shape = {16, 16, 3}};
        CHECK(layout(&t, VX_TYPE_INT16) && t.bytes == 1536 && t.stride[2] == 512);
        t.shape[0] = t.shape[1] = UINT32_MAX;
        CHECK(!layout(&t, VX_TYPE_INT16));
        t.shape[0] = 0;
        CHECK(!layout(&t, VX_TYPE_INT16));
        puts("NBG tensor layout passed");
        return 0;
    }
    if (argc < 4) {
        fprintf(stderr, "Usage: a733-nbg-run MODEL INPUT... -- OUTPUT...\n");
        return 2;
    }
    ctx = vxCreateContext();
    CHECK(VALID(ctx));
    graph = vxCreateGraph(ctx);
    CHECK(VALID(graph));
    kernel = vxImportKernelFromURL(ctx, VX_VIVANTE_IMPORT_KERNEL_FROM_FILE, argv[1]);
    CHECK(VALID(kernel));
    CHECK(vxQueryKernel(kernel, VX_KERNEL_PARAMETERS, &count, sizeof(count)) == VX_SUCCESS);
    CHECK(count && count == (unsigned)(argc - 3));
    node = vxCreateGenericNode(graph, kernel);
    CHECK(VALID(node));
    tensors = calloc(count, sizeof(*tensors));
    CHECK(tensors);
    for (vx_uint32 i = 0; i < count; ++i) {
        CHECK(bind_tensor(ctx, kernel, node, i, &tensors[i]));
        if (tensors[i].direction == VX_INPUT)
            ++inputs;
        else
            ++outputs;
    }
    CHECK(inputs && outputs && !strcmp(argv[2 + inputs], "--"));
    CHECK(vxVerifyGraph(graph) == VX_SUCCESS);
    unsigned in = 2, out = 3 + inputs;
    for (vx_uint32 i = 0; i < count; ++i)
        if (tensors[i].direction == VX_INPUT)
            CHECK(transfer(&tensors[i], argv[in++]));
    CHECK(vxProcessGraph(graph) == VX_SUCCESS);
    for (vx_uint32 i = 0; i < count; ++i)
        if (tensors[i].direction == VX_OUTPUT)
            CHECK(transfer(&tensors[i], argv[out++]));
    rc = 0;
done:
    for (vx_uint32 i = 0; tensors && i < count; ++i)
        if (tensors[i].handle)
            vxReleaseTensor(&tensors[i].handle);
    free(tensors);
    if (node) vxReleaseNode(&node);
    if (kernel) vxReleaseKernel(&kernel);
    if (graph) vxReleaseGraph(&graph);
    if (ctx) vxReleaseContext(&ctx);
    return rc;
}
