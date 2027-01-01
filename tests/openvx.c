// SPDX-License-Identifier: MIT
#include <stdio.h>
#include <string.h>
#include <VX/vx.h>
#include <VX/vx_khr_nn.h>

#define CHECK(x) do { if (!(x)) { \
    fprintf(stderr, "%s failed\n", #x); goto done; \
} } while (0)

int main(int argc, char **argv)
{
    const vx_size dimensions[] = {16, 16, 1, 1};
    const vx_size start[] = {0, 0, 0, 0};
    const vx_size stride[] = {2, 32, 512, 512};
    vx_int16 source[256], result[256];
    vx_context context = NULL;
    vx_graph graph = NULL;
    vx_tensor input = NULL, output = NULL;
    vx_node node = NULL;
    int rc = 1;

    if (argc == 2 && !strcmp(argv[1], "--abi")) {
        puts("OpenVX executable loaded");
        return 0;
    }
    if (argc != 2 || strcmp(argv[1], "--hardware"))
        return 2;

    for (int i = 0; i < 256; i++) {
        source[i] = (i - 128) * 16;
        result[i] = -1;
    }
    context = vxCreateContext();
    CHECK(context && vxGetStatus((vx_reference)context) == VX_SUCCESS);
    graph = vxCreateGraph(context);
    CHECK(graph && vxGetStatus((vx_reference)graph) == VX_SUCCESS);
    input = vxCreateTensor(context, 4, dimensions, VX_TYPE_INT16, 8);
    output = vxCreateTensor(context, 4, dimensions, VX_TYPE_INT16, 8);
    CHECK(input && vxGetStatus((vx_reference)input) == VX_SUCCESS);
    CHECK(output && vxGetStatus((vx_reference)output) == VX_SUCCESS);
    node = vxActivationLayer(graph, input, VX_NN_ACTIVATION_RELU, 0, 0, output);
    CHECK(node && vxGetStatus((vx_reference)node) == VX_SUCCESS);
    CHECK(vxVerifyGraph(graph) == VX_SUCCESS);
    CHECK(vxCopyTensorPatch(input, 4, start, dimensions, stride, source,
                            VX_WRITE_ONLY, VX_MEMORY_TYPE_HOST) == VX_SUCCESS);
    CHECK(vxProcessGraph(graph) == VX_SUCCESS);
    CHECK(vxCopyTensorPatch(output, 4, start, dimensions, stride, result,
                            VX_READ_ONLY, VX_MEMORY_TYPE_HOST) == VX_SUCCESS);
    for (int i = 0; i < 256; i++)
        CHECK(result[i] == (source[i] > 0 ? source[i] : 0));
    rc = 0;

done:
    if (node && vxReleaseNode(&node)) rc = 1;
    if (output && vxReleaseTensor(&output)) rc = 1;
    if (input && vxReleaseTensor(&input)) rc = 1;
    if (graph && vxReleaseGraph(&graph)) rc = 1;
    if (context && vxReleaseContext(&context)) rc = 1;
    if (!rc)
        puts("OpenVX ReLU passed for 256 tensor elements");
    return rc;
}
