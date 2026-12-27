// RTInstances.z stores floatBitsToUint(cutoff) + 1. Older providers leave
// this lane at zero. Opaque PBR hits can skip the texture fetch entirely.
float rtAlphaCutoff(uvec4 instanceData) {
    return instanceData.z == 0u ? 0.5 : uintBitsToFloat(instanceData.z - 1u);
}
