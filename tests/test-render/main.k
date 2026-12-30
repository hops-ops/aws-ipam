
import models.io.upbound.dev.meta.v1alpha1 as metav1alpha1

# =============================================================================
# Unit Tests for AWS IPAM Configuration
# =============================================================================
# Philosophy: Test YOUR API behavior, not the provider's API.
# - Conditional rendering: When flag X is set, these resources render
# - Configuration mapping: When flag Y is set, provider resources configure correctly
# - Default values: When field Z is omitted, it defaults appropriately
# - Edge cases: When A and B are set, the interaction produces expected output
# =============================================================================

# An observed, ready resource as Crossplane passes it to the composition.
_observed = lambda kind: str, name: str, key: str, atProvider: {str:} -> {str:} {
    {
        apiVersion = "ec2.aws.m.upbound.io/v1beta1"
        kind = kind
        metadata = {
            name = name
            annotations = {"crossplane.io/composition-resource-name" = key}
        }
        status = {
            conditions = [{type = "Ready", status = "True"}]
            atProvider = atProvider
        }
    }
}

_observed_ipam = lambda name: str -> {str:} {
    _observed("VPCIpam", name, "ipam", {
        id = "ipam-test"
        privateDefaultScopeId = "ipam-scope-private-test"
        publicDefaultScopeId = "ipam-scope-public-test"
    })
}

_ref = lambda kind: str, name: str -> {str:} {
    {apiVersion = "ec2.aws.m.upbound.io/v1beta1", kind = kind, name = name}
}

_items = [

    # =========================================================================
    # Test: Basic IPAM renders with correct defaults
    # =========================================================================
    # When: Minimal spec with required fields only
    # Then: IPAM renders with default managementPolicies, default providerConfig, default tags
    metav1alpha1.CompositionTest{
        metadata.name = "basic-ipam-defaults"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-defaults"
                spec = {
                    region = "us-west-2"
                    pools.ipv4 = [{name = "default-pool", cidr = "10.0.0.0/8"}]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-defaults"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-test"
                            privateDefaultScopeId = "ipam-scope-private-test"
                            publicDefaultScopeId = "ipam-scope-public-test"
                        }
                    }
                }
            ]
            assertResources = [
                # IPAM should have default managementPolicies and providerConfig
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata.name = "test-defaults"
                    spec = {
                        managementPolicies = ["*"]
                        providerConfigRef = {name = "default", kind = "ProviderConfig"}
                        forProvider.tags = {
                            "hops.ops.com.ai/managed" = "true"
                            "hops.ops.com.ai/ipam" = "test-defaults"
                        }
                    }
                }
                # Pool should inherit defaults
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-defaults-default-pool"
                    spec = {
                        managementPolicies = ["*"]
                        providerConfigRef = {name = "default", kind = "ProviderConfig"}
                        forProvider.tags = {
                            "hops.ops.com.ai/managed" = "true"
                            "hops.ops.com.ai/ipam" = "test-defaults"
                            "hops.ops.com.ai/ipam-pool" = "default-pool"
                        }
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Custom providerConfigRef with kind=ClusterProviderConfig
    # =========================================================================
    # When: providerConfigRef.kind = ClusterProviderConfig
    # Then: All resources use the specified kind
    metav1alpha1.CompositionTest{
        metadata.name = "cluster-provider-config"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-cluster-pc"
                spec = {
                    region = "us-east-1"
                    providerConfigRef = {
                        name = "my-cluster-config"
                        kind = "ClusterProviderConfig"
                    }
                    pools.ipv4 = [{name = "pool", cidr = "172.16.0.0/12"}]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-cluster-pc"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-cluster"
                            privateDefaultScopeId = "ipam-scope-private-cluster"
                            publicDefaultScopeId = "ipam-scope-public-cluster"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata.name = "test-cluster-pc"
                    spec.providerConfigRef = {
                        name = "my-cluster-config"
                        kind = "ClusterProviderConfig"
                    }
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-cluster-pc-pool"
                    spec.providerConfigRef = {
                        name = "my-cluster-config"
                        kind = "ClusterProviderConfig"
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Tags merge with defaults
    # =========================================================================
    # When: Custom tags provided in pool config
    # Then: Tags merge with default managed/ipam tags
    metav1alpha1.CompositionTest{
        metadata.name = "tags-merge-with-defaults"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-tags"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [{
                        name = "tagged-pool"
                        cidr = "10.0.0.0/8"
                        tags = {
                            Environment = "production"
                            Team = "platform"
                        }
                    }]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-tags"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-tags"
                            privateDefaultScopeId = "ipam-scope-private-tags"
                            publicDefaultScopeId = "ipam-scope-public-tags"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-tags-tagged-pool"
                    spec.forProvider.tags = {
                        "hops.ops.com.ai/managed" = "true"
                        "hops.ops.com.ai/ipam" = "test-tags"
                        "hops.ops.com.ai/ipam-pool" = "tagged-pool"
                        Environment = "production"
                        Team = "platform"
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Operating regions auto-computed from pool regions
    # =========================================================================
    # When: Pools have different regions/locales
    # Then: IPAM operatingRegions includes all unique regions
    metav1alpha1.CompositionTest{
        metadata.name = "operating-regions-auto-computed"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-regions"
                spec = {
                    region = "us-east-1"
                    operatingRegions = ["eu-west-1"]
                    pools.ipv4 = [
                        {name = "global", cidr = "10.0.0.0/8"}
                        {name = "us-west", cidr = "10.1.0.0/16", locale = "us-west-2"}
                    ]
                }
            }
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata.name = "test-regions"
                    spec.forProvider.operatingRegions = [
                        {regionName = "eu-west-1"}
                        {regionName = "us-east-1"}
                        {regionName = "us-west-2"}
                    ]
                }
            ]
        }
    }

    # =========================================================================
    # Test: Pool allocation constraints
    # =========================================================================
    # When: Pool has allocation netmask constraints
    # Then: VPCIpamPool has correct allocation fields
    metav1alpha1.CompositionTest{
        metadata.name = "pool-allocation-constraints"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-alloc"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [{
                        name = "constrained"
                        cidr = "10.0.0.0/8"
                        allocations.netmaskLength = {
                            default = 16
                            min = 16
                            max = 24
                        }
                    }]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-alloc"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-alloc"
                            privateDefaultScopeId = "ipam-scope-private-alloc"
                            publicDefaultScopeId = "ipam-scope-public-alloc"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-alloc-constrained"
                    spec.forProvider = {
                        allocationDefaultNetmaskLength = 16
                        allocationMinNetmaskLength = 16
                        allocationMaxNetmaskLength = 24
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: IPv4 pool with locale creates localized pool
    # =========================================================================
    # When: IPv4 pool has locale set
    # Then: VPCIpamPool has locale field
    metav1alpha1.CompositionTest{
        metadata.name = "pool-with-locale"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-locale"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [{
                        name = "regional"
                        cidr = "10.0.0.0/16"
                        locale = "us-west-2"
                        region = "us-east-1"
                    }]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-locale"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-locale"
                            privateDefaultScopeId = "ipam-scope-private-locale"
                            publicDefaultScopeId = "ipam-scope-public-locale"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-locale-regional"
                    spec.forProvider = {
                        locale = "us-west-2"
                        region = "us-east-1"
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: IPv6 ULA pool uses private scope
    # =========================================================================
    # When: IPv6 ULA pool defined
    # Then: Pool uses privateDefaultScopeId and addressFamily=ipv6
    metav1alpha1.CompositionTest{
        metadata.name = "ipv6-ula-uses-private-scope"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-ula"
                spec = {
                    region = "us-east-1"
                    pools = {
                        ipv4 = [{name = "v4", cidr = "10.0.0.0/8"}]
                        ipv6.ula = [{
                            name = "private-v6"
                            netmaskLength = 48
                            allocations.netmaskLength.default = 56
                        }]
                    }
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-ula"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-ula"
                            privateDefaultScopeId = "ipam-scope-private-ula"
                            publicDefaultScopeId = "ipam-scope-public-ula"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-ula-private-v6"
                    spec.forProvider = {
                        addressFamily = "ipv6"
                        ipamScopeId = "ipam-scope-private-ula"
                        allocationDefaultNetmaskLength = 56
                    }
                }
                # CIDR should use netmaskLength for ULA
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-ula-private-v6-cidr"
                    spec.forProvider.netmaskLength = 48
                }
            ]
        }
    }

    # =========================================================================
    # Test: IPv6 GUA pool uses public scope with Amazon-provided CIDR
    # =========================================================================
    # When: IPv6 GUA pool defined
    # Then: Pool uses publicDefaultScopeId, publicIpSource=amazon, awsService=ec2
    metav1alpha1.CompositionTest{
        metadata.name = "ipv6-gua-uses-public-scope"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-gua"
                spec = {
                    region = "us-east-1"
                    pools = {
                        ipv4 = [{name = "v4", cidr = "10.0.0.0/8"}]
                        ipv6.gua = [{
                            name = "public-v6"
                            netmaskLength = 52
                            allocations.netmaskLength.default = 56
                        }]
                    }
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-gua"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-gua"
                            privateDefaultScopeId = "ipam-scope-private-gua"
                            publicDefaultScopeId = "ipam-scope-public-gua"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-gua-public-v6"
                    spec.forProvider = {
                        addressFamily = "ipv6"
                        ipamScopeId = "ipam-scope-public-gua"
                        publicIpSource = "amazon"
                        awsService = "ec2"
                        allocationDefaultNetmaskLength = 56
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Child pool waits for parent pool to be ready
    # =========================================================================
    # When: Child pool (sourcePoolRef) defined but parent not ready
    # Then: Child pool does NOT render
    metav1alpha1.CompositionTest{
        metadata.name = "child-pool-waits-for-parent"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-child-wait"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [
                        {name = "parent", cidr = "10.0.0.0/8"}
                        {name = "child", sourcePoolRef = "parent", cidr = "10.0.0.0/16"}
                    ]
                }
            }
            # IPAM ready but parent pool NOT observed - child should not render
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-child-wait"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-child-wait"
                            privateDefaultScopeId = "ipam-scope-private-child"
                            publicDefaultScopeId = "ipam-scope-public-child"
                        }
                    }
                }
            ]
            # Only parent pool should render - child is gated
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-child-wait-parent"
                    spec.forProvider.addressFamily = "ipv4"
                }
            ]
        }
    }

    # =========================================================================
    # Test: Child pool renders with parent pool ID when parent is ready
    # =========================================================================
    # When: Parent pool is observed as ready
    # Then: Child pool renders with sourceIpamPoolId and inherited ipamScopeId
    metav1alpha1.CompositionTest{
        metadata.name = "child-pool-uses-parent-ids"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-child"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [
                        {name = "parent", cidr = "10.0.0.0/8"}
                        {name = "child", sourcePoolRef = "parent", cidr = "10.0.0.0/16"}
                    ]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-child"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-child"
                            privateDefaultScopeId = "ipam-scope-private-child"
                            publicDefaultScopeId = "ipam-scope-public-child"
                        }
                    }
                }
                # Parent pool is ready
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata = {
                        name = "test-child-parent"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam-pool-parent"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-pool-parent-123"
                            arn = "arn:aws:ec2:us-east-1:123456789012:ipam-pool/ipam-pool-parent-123"
                            ipamScopeId = "ipam-scope-private-child"
                        }
                    }
                }
            ]
            assertResources = [
                # Child pool should have sourceIpamPoolId and inherited scope
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-child-child"
                    spec.forProvider = {
                        sourceIpamPoolId = "ipam-pool-parent-123"
                        ipamScopeId = "ipam-scope-private-child"
                        addressFamily = "ipv4"
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: External name annotation for IPAM adoption
    # =========================================================================
    # When: spec.externalName is set
    # Then: VPCIpam has crossplane.io/external-name annotation
    metav1alpha1.CompositionTest{
        metadata.name = "ipam-external-name-adoption"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-adopt"
                spec = {
                    region = "us-east-1"
                    externalName = "ipam-0123456789abcdef0"
                    pools.ipv4 = [{name = "pool", cidr = "10.0.0.0/8"}]
                }
            }
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-adopt"
                        annotations = {"crossplane.io/external-name" = "ipam-0123456789abcdef0"}
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Pool external name annotation for adoption
    # =========================================================================
    # When: imports.pools and imports.poolCidrs are set
    # Then: VPCIpamPool and VPCIpamPoolCidr have crossplane.io/external-name annotation
    metav1alpha1.CompositionTest{
        metadata.name = "pool-external-name-adoption"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-adopt-pool"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [{
                        name = "adopted"
                        cidr = "10.0.0.0/8"
                        externalName = "ipam-pool-0123456789abcdef0"
                        cidrExternalName = "10.0.0.0/8_ipam-pool-0123456789abcdef0"
                    }]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-adopt-pool"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-adopt"
                            privateDefaultScopeId = "ipam-scope-private-adopt"
                            publicDefaultScopeId = "ipam-scope-public-adopt"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata = {
                        name = "test-adopt-pool-adopted"
                        annotations = {"crossplane.io/external-name" = "ipam-pool-0123456789abcdef0"}
                    }
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata = {
                        name = "test-adopt-pool-adopted-cidr"
                        annotations = {"crossplane.io/external-name" = "10.0.0.0/8_ipam-pool-0123456789abcdef0"}
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Custom scope renders VPCIpamScope
    # =========================================================================
    # When: spec.scopes defined
    # Then: VPCIpamScope resources are created
    metav1alpha1.CompositionTest{
        metadata.name = "custom-scope-renders"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-scope"
                spec = {
                    region = "us-east-1"
                    scopes = [{
                        name = "team-a"
                        description = "Isolated scope for Team A"
                        tags = {team = "a"}
                    }]
                    pools.ipv4 = [{name = "pool", cidr = "10.0.0.0/8"}]
                }
            }
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamScope"
                    metadata = {
                        name = "test-scope-scope-team-a"
                        labels = {"hops.ops.com.ai/ipam-scope" = "team-a"}
                    }
                    spec.forProvider = {
                        description = "Isolated scope for Team A"
                        ipamIdRef.name = "test-scope"
                        tags = {
                            "hops.ops.com.ai/managed" = "true"
                            "hops.ops.com.ai/ipam" = "test-scope"
                            "hops.ops.com.ai/ipam-scope" = "team-a"
                            team = "a"
                        }
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Pool with scopeRef uses custom scope
    # =========================================================================
    # When: Pool has scopeRef pointing to a custom scope
    # Then: VPCIpamPool uses ipamScopeIdRef instead of ipamScopeId
    metav1alpha1.CompositionTest{
        metadata.name = "pool-uses-custom-scope"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-scope-ref"
                spec = {
                    region = "us-east-1"
                    scopes = [{name = "custom"}]
                    pools.ipv4 = [{
                        name = "scoped-pool"
                        cidr = "10.0.0.0/8"
                        scopeRef = "custom"
                    }]
                }
            }
            # No observed resources needed - scopeRef uses ipamScopeIdRef
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-scope-ref-scoped-pool"
                    spec.forProvider.ipamScopeIdRef.name = "test-scope-ref-scope-custom"
                }
            ]
        }
    }

    # =========================================================================
    # Test: Management policies cascade from global to pool
    # =========================================================================
    # When: Pool has no managementPolicies but global has custom
    # Then: Pool inherits global managementPolicies
    metav1alpha1.CompositionTest{
        metadata.name = "management-policies-inheritance"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-mgmt"
                spec = {
                    region = "us-east-1"
                    managementPolicies = ["Observe"]
                    pools.ipv4 = [{name = "inherits", cidr = "10.0.0.0/8"}]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-mgmt"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-mgmt"
                            privateDefaultScopeId = "ipam-scope-private-mgmt"
                            publicDefaultScopeId = "ipam-scope-public-mgmt"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata.name = "test-mgmt"
                    spec.managementPolicies = ["Observe"]
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-mgmt-inherits"
                    spec.managementPolicies = ["Observe"]
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-mgmt-inherits-cidr"
                    spec.managementPolicies = ["Observe"]
                }
            ]
        }
    }

    # =========================================================================
    # Test: Pool overrides global management policies
    # =========================================================================
    # When: Pool has explicit managementPolicies
    # Then: Pool uses its own policies, not global
    metav1alpha1.CompositionTest{
        metadata.name = "management-policies-override"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-override"
                spec = {
                    region = "us-east-1"
                    managementPolicies = ["*"]
                    pools.ipv4 = [
                        {name = "observe-only", cidr = "10.0.0.0/8", managementPolicies = ["Observe"]}
                        {name = "full-manage", cidr = "172.16.0.0/12"}
                        {name = "adopted", cidr = "192.168.0.0/16", managementPolicies = ["Observe", "Update"], cidrManagementPolicies = ["Observe"]}
                    ]
                    pools.ipv6 = {
                        ula = [{name = "private", netmaskLength = 48, managementPolicies = ["Observe", "Update"], cidrManagementPolicies = []}]
                        gua = [{name = "public", locale = "us-east-1", netmaskLength = 52, managementPolicies = ["Observe", "Update"], cidrManagementPolicies = ["Observe"]}]
                    }
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-override"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-override"
                            privateDefaultScopeId = "ipam-scope-private-override"
                            publicDefaultScopeId = "ipam-scope-public-override"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-override-observe-only"
                    spec.managementPolicies = ["Observe"]
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-override-full-manage"
                    spec.managementPolicies = ["*"]
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-override-observe-only-cidr"
                    spec.managementPolicies = ["Observe"]
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-override-full-manage-cidr"
                    spec.managementPolicies = ["*"]
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-override-adopted"
                    spec.managementPolicies = ["Observe", "Update"]
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-override-adopted-cidr"
                    spec.managementPolicies = ["Observe"]
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-override-private-cidr"
                    spec.managementPolicies = []
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-override-public-cidr"
                    spec.managementPolicies = ["Observe"]
                }
            ]
        }
    }

    # =========================================================================
    # Test: Pool labels propagate to resources
    # =========================================================================
    # When: Pool has custom labels
    # Then: VPCIpamPool has merged labels including hops.ops.com.ai/ipam-pool
    metav1alpha1.CompositionTest{
        metadata.name = "pool-labels-propagate"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-labels"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [{
                        name = "labeled"
                        cidr = "10.0.0.0/8"
                        labels = {
                            "pool-type" = "global"
                            "environment" = "prod"
                        }
                    }]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-labels"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-labels"
                            privateDefaultScopeId = "ipam-scope-private-labels"
                            publicDefaultScopeId = "ipam-scope-public-labels"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata = {
                        name = "test-labels-labeled"
                        labels = {
                            "hops.ops.com.ai/ipam-pool" = "labeled"
                            "pool-type" = "global"
                            "environment" = "prod"
                        }
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: IPv4 pool without IPAM observed doesn't render
    # =========================================================================
    # When: IPAM not observed yet
    # Then: Pool doesn't render (needs privateDefaultScopeId)
    metav1alpha1.CompositionTest{
        metadata.name = "pool-waits-for-ipam"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-wait"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [{name = "waiting", cidr = "10.0.0.0/8"}]
                }
            }
            # No observed resources - IPAM not ready
            observedResources = []
            # Only IPAM should render - pool is gated on IPAM scope
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata.name = "test-wait"
                }
            ]
        }
    }

    # =========================================================================
    # Test: forProvider pass-through for VPCIpam
    # =========================================================================
    # When: spec.forProvider has custom fields
    # Then: Those fields are merged into VPCIpam forProvider
    metav1alpha1.CompositionTest{
        metadata.name = "ipam-forprovider-passthrough"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-fp"
                spec = {
                    region = "us-east-1"
                    forProvider = {
                        tier = "advanced"
                        enablePrivateGua = True
                    }
                    pools.ipv4 = [{name = "pool", cidr = "10.0.0.0/8"}]
                }
            }
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata.name = "test-fp"
                    spec.forProvider = {
                        tier = "advanced"
                        enablePrivateGua = True
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Pool forProvider pass-through
    # =========================================================================
    # When: Pool has forProvider custom fields
    # Then: Those fields are merged into VPCIpamPool forProvider
    metav1alpha1.CompositionTest{
        metadata.name = "pool-forprovider-passthrough"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-pool-fp"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [{
                        name = "custom"
                        cidr = "10.0.0.0/8"
                        forProvider = {
                            autoImport = True
                            allocationResourceTags = {PoolName = "custom"}
                        }
                    }]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-pool-fp"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-pool-fp"
                            privateDefaultScopeId = "ipam-scope-private-fp"
                            publicDefaultScopeId = "ipam-scope-public-fp"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-pool-fp-custom"
                    spec.forProvider = {
                        autoImport = True
                        allocationResourceTags = {PoolName = "custom"}
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Pool with netmaskLength instead of cidr uses auto-assign
    # =========================================================================
    # When: IPv4 pool has netmaskLength (child pool scenario)
    # Then: VPCIpamPoolCidr uses netmaskLength instead of cidr
    metav1alpha1.CompositionTest{
        metadata.name = "pool-netmask-length-auto-assign"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-netmask"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [
                        {name = "parent", cidr = "10.0.0.0/8"}
                        {name = "child", sourcePoolRef = "parent", netmaskLength = 16}
                    ]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-netmask"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-netmask"
                            privateDefaultScopeId = "ipam-scope-private-netmask"
                            publicDefaultScopeId = "ipam-scope-public-netmask"
                        }
                    }
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata = {
                        name = "test-netmask-parent"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam-pool-parent"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-pool-parent-nm"
                            ipamScopeId = "ipam-scope-private-netmask"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-netmask-child-cidr"
                    spec.forProvider.netmaskLength = 16
                }
            ]
        }
    }

    # =========================================================================
    # Test: Scope external name for adoption
    # =========================================================================
    # When: Scope has externalName
    # Then: VPCIpamScope has crossplane.io/external-name annotation
    metav1alpha1.CompositionTest{
        metadata.name = "scope-external-name-adoption"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-scope-adopt"
                spec = {
                    region = "us-east-1"
                    scopes = [{
                        name = "adopted"
                        externalName = "ipam-scope-0123456789abcdef0"
                    }]
                    pools.ipv4 = [{name = "pool", cidr = "10.0.0.0/8"}]
                }
            }
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamScope"
                    metadata = {
                        name = "test-scope-adopt-scope-adopted"
                        annotations = {"crossplane.io/external-name" = "ipam-scope-0123456789abcdef0"}
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Pool tags and labels stay on their own pool
    # =========================================================================
    # When: Two pools have different tags and labels
    # Then: Each pool carries its own name and values, never another pool's,
    #       and the IPAM carries no pool-specific tag or label
    # Regression: sprig merge writes into its first argument, so merging into
    # the shared base map gave every pool (and the IPAM) the first pool's values.
    metav1alpha1.CompositionTest{
        metadata.name = "pool-tags-and-labels-stay-per-pool"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-leak"
                spec = {
                    region = "us-east-1"
                    tags = {env = "prod"}
                    pools = {
                        ipv4 = [
                            {name = "pool-a", cidr = "10.0.0.0/16", tags = {team = "a"}, labels = {tier = "a"}}
                            {name = "pool-b", cidr = "10.1.0.0/16", tags = {team = "b"}, labels = {tier = "b"}}
                        ]
                        ipv6.ula = [{name = "pool-c", netmaskLength = 48, tags = {team = "c"}}]
                    }
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-leak"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-test"
                            privateDefaultScopeId = "ipam-scope-private-test"
                            publicDefaultScopeId = "ipam-scope-public-test"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-leak"
                        "(contains(keys(labels), 'hops.ops.com.ai/ipam-pool'))" = False
                        "(contains(keys(labels), 'tier'))" = False
                    }
                    spec.forProvider = {
                        "(contains(keys(tags), 'hops.ops.com.ai/ipam-pool'))" = False
                        "(contains(keys(tags), 'team'))" = False
                        tags = {env = "prod"}
                    }
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata = {
                        name = "test-leak-pool-a"
                        labels = {"hops.ops.com.ai/ipam-pool" = "pool-a", tier = "a"}
                    }
                    spec.forProvider.tags = {
                        "hops.ops.com.ai/ipam-pool" = "pool-a"
                        team = "a"
                        env = "prod"
                    }
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata = {
                        name = "test-leak-pool-b"
                        labels = {"hops.ops.com.ai/ipam-pool" = "pool-b", tier = "b"}
                    }
                    spec.forProvider.tags = {
                        "hops.ops.com.ai/ipam-pool" = "pool-b"
                        team = "b"
                        env = "prod"
                    }
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata = {
                        name = "test-leak-pool-c"
                        labels = {"hops.ops.com.ai/ipam-pool" = "pool-c"}
                        "(contains(keys(labels), 'tier'))" = False
                    }
                    spec.forProvider.tags = {
                        "hops.ops.com.ai/ipam-pool" = "pool-c"
                        team = "c"
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Scope tags and labels stay on their own scope
    # =========================================================================
    # When: Two custom scopes have different tags, and a pool uses one of them
    # Then: Each scope carries its own name and tags; the pool carries no scope tag
    metav1alpha1.CompositionTest{
        metadata.name = "scope-tags-and-labels-stay-per-scope"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-scope-leak"
                spec = {
                    region = "us-east-1"
                    scopes = [
                        {name = "team-a", tags = {team = "a"}}
                        {name = "team-b", tags = {team = "b"}}
                    ]
                    pools.ipv4 = [{name = "pool", cidr = "10.0.0.0/8", scopeRef = "team-b"}]
                }
            }
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamScope"
                    metadata = {
                        name = "test-scope-leak-scope-team-a"
                        labels = {"hops.ops.com.ai/ipam-scope" = "team-a"}
                    }
                    spec.forProvider.tags = {"hops.ops.com.ai/ipam-scope" = "team-a", team = "a"}
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamScope"
                    metadata = {
                        name = "test-scope-leak-scope-team-b"
                        labels = {"hops.ops.com.ai/ipam-scope" = "team-b"}
                    }
                    spec.forProvider.tags = {"hops.ops.com.ai/ipam-scope" = "team-b", team = "b"}
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata = {
                        name = "test-scope-leak-pool"
                        "(contains(keys(labels), 'hops.ops.com.ai/ipam-scope'))" = False
                    }
                    spec.forProvider = {
                        ipamScopeIdRef.name = "test-scope-leak-scope-team-b"
                        "(contains(keys(tags), 'hops.ops.com.ai/ipam-scope'))" = False
                        "(contains(keys(tags), 'team'))" = False
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Scope forProvider overrides template defaults
    # =========================================================================
    # When: A scope sets forProvider.description and forProvider.tags
    # Then: VPCIpamScope has exactly those (tags replace the default set), so an
    #       imported scope can be matched to what it already is
    metav1alpha1.CompositionTest{
        metadata.name = "scope-forprovider-override"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-scope-fp"
                spec = {
                    region = "us-east-1"
                    managementPolicies = ["Observe"]
                    scopes = [{
                        name = "legacy"
                        externalName = "ipam-scope-0123456789abcdef0"
                        forProvider = {
                            description = "Legacy: isolated scope"
                            tags = {Owner = "network"}
                        }
                    }]
                }
            }
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamScope"
                    metadata = {
                        name = "test-scope-fp-scope-legacy"
                        annotations = {"crossplane.io/external-name" = "ipam-scope-0123456789abcdef0"}
                    }
                    spec = {
                        managementPolicies = ["Observe"]
                        forProvider = {
                            description = "Legacy: isolated scope"
                            tags = {Owner = "network"}
                            "(length(keys(tags)))" = 1
                        }
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: IPAM without IPv4 pools
    # =========================================================================
    # When: Only an IPv6 ULA pool is defined (no pools.ipv4)
    # Then: The IPAM and the ULA pool render, and status.pools.ipv4 is empty.
    #       (`up test` does not check the XR against its XRD; that pools.ipv4 is
    #       optional in the schema is covered by examples/ipams/ipv6-only.yaml
    #       in `make validate`.)
    metav1alpha1.CompositionTest{
        metadata.name = "ipv6-only-ipam"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-v6-only"
                spec = {
                    region = "us-east-1"
                    pools.ipv6.ula = [{name = "private-v6", netmaskLength = 48}]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-v6-only"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-test"
                            privateDefaultScopeId = "ipam-scope-private-test"
                            publicDefaultScopeId = "ipam-scope-public-test"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata.name = "test-v6-only"
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-v6-only-private-v6"
                    spec.forProvider.addressFamily = "ipv6"
                }
                {
                    apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                    kind = "IPAM"
                    metadata.name = "test-v6-only"
                    status.pools.ipv4 = []
                }
            ]
        }
    }

    # =========================================================================
    # Test: IPAM without any pool
    # =========================================================================
    # When: spec.pools is omitted
    # Then: Only the IPAM renders and status.pools lists no pool
    metav1alpha1.CompositionTest{
        metadata.name = "ipam-without-pools"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-empty"
                spec = {
                    region = "us-east-1"
                    externalName = "ipam-0123456789abcdef0"
                    managementPolicies = ["Observe"]
                }
            }
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-empty"
                        annotations = {"crossplane.io/external-name" = "ipam-0123456789abcdef0"}
                    }
                    spec.managementPolicies = ["Observe"]
                }
                {
                    apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                    kind = "IPAM"
                    metadata.name = "test-empty"
                    status.pools = {ipv4 = [], ipv6 = {ula = [], gua = []}}
                }
            ]
        }
    }

    # =========================================================================
    # Test: IPv6 ULA pool with a stated CIDR
    # =========================================================================
    # When: A ULA pool sets cidr (and cidrExternalName to import it)
    # Then: VPCIpamPoolCidr has that cidr, no netmaskLength, and the external name
    metav1alpha1.CompositionTest{
        metadata.name = "ipv6-ula-stated-cidr"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-ula-cidr"
                spec = {
                    region = "us-east-1"
                    managementPolicies = ["Observe"]
                    pools.ipv6.ula = [{
                        name = "private-v6"
                        externalName = "ipam-pool-0aaaaaaaaaaaaaaaa"
                        cidr = "fd12:3456:789a::/48"
                        cidrExternalName = "fd12:3456:789a::/48_ipam-pool-0aaaaaaaaaaaaaaaa"
                    }]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-ula-cidr"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-test"
                            privateDefaultScopeId = "ipam-scope-private-test"
                            publicDefaultScopeId = "ipam-scope-public-test"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata = {
                        name = "test-ula-cidr-private-v6-cidr"
                        annotations = {"crossplane.io/external-name" = "fd12:3456:789a::/48_ipam-pool-0aaaaaaaaaaaaaaaa"}
                    }
                    spec = {
                        managementPolicies = ["Observe"]
                        forProvider = {
                            cidr = "fd12:3456:789a::/48"
                            "(contains(keys(@), 'netmaskLength'))" = False
                        }
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: IPv6 GUA pools with a stated CIDR
    # =========================================================================
    # When: A top-level GUA pool and its child pool both set cidr
    # Then: Each gets a VPCIpamPoolCidr with that cidr and no netmaskLength;
    #       the child pool without cidr still renders (and, as before, has no CIDR)
    metav1alpha1.CompositionTest{
        metadata.name = "ipv6-gua-stated-cidr"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-gua-cidr"
                spec = {
                    region = "us-east-1"
                    pools.ipv6.gua = [
                        {name = "public-v6", cidr = "2600:1f26:47:c000::/52"}
                        {name = "public-v6-use1", sourcePoolRef = "public-v6", locale = "us-east-1", cidr = "2600:1f26:47:c000::/56"}
                        {name = "public-v6-usw2", sourcePoolRef = "public-v6", locale = "us-west-2"}
                    ]
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-gua-cidr"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-test"
                            privateDefaultScopeId = "ipam-scope-private-test"
                            publicDefaultScopeId = "ipam-scope-public-test"
                        }
                    }
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata = {
                        name = "test-gua-cidr-public-v6"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam-pool-public-v6"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-pool-0bbbbbbbbbbbbbbbb"
                            ipamScopeId = "ipam-scope-public-test"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-gua-cidr-public-v6-cidr"
                    spec.forProvider = {
                        cidr = "2600:1f26:47:c000::/52"
                        "(contains(keys(@), 'netmaskLength'))" = False
                    }
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-gua-cidr-public-v6-use1-cidr"
                    spec.forProvider = {
                        cidr = "2600:1f26:47:c000::/56"
                        ipamPoolIdRef.name = "test-gua-cidr-public-v6-use1"
                        "(contains(keys(@), 'netmaskLength'))" = False
                    }
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-gua-cidr-public-v6-usw2"
                    spec.forProvider.sourceIpamPoolId = "ipam-pool-0bbbbbbbbbbbbbbbb"
                }
            ]
        }
    }

    # =========================================================================
    # Test: Descriptions are written as strings whatever they contain
    # =========================================================================
    # When: Pool and scope descriptions contain ": " and " #" (special in YAML)
    # Then: The render succeeds and the descriptions arrive unchanged
    metav1alpha1.CompositionTest{
        metadata.name = "descriptions-with-yaml-special-characters"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-desc"
                spec = {
                    region = "us-east-1"
                    scopes = [{name = "team-a", description = "Team A: isolated #1"}]
                    pools = {
                        ipv4 = [{name = "v4", cidr = "10.0.0.0/8", description = "Prod: primary pool #1"}]
                        ipv6 = {
                            ula = [{name = "ula", netmaskLength = 48, description = "ULA: private #2"}]
                            gua = [{name = "gua", description = "GUA: public #3"}]
                        }
                    }
                }
            }
            observedResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpam"
                    metadata = {
                        name = "test-desc"
                        annotations = {"crossplane.io/composition-resource-name" = "ipam"}
                    }
                    status = {
                        conditions = [{type = "Ready", status = "True"}]
                        atProvider = {
                            id = "ipam-test"
                            privateDefaultScopeId = "ipam-scope-private-test"
                            publicDefaultScopeId = "ipam-scope-public-test"
                        }
                    }
                }
            ]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamScope"
                    metadata.name = "test-desc-scope-team-a"
                    spec.forProvider.description = "Team A: isolated #1"
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-desc-v4"
                    spec.forProvider.description = "Prod: primary pool #1"
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-desc-ula"
                    spec.forProvider.description = "ULA: private #2"
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-desc-gua"
                    spec.forProvider.description = "GUA: public #3"
                }
            ]
        }
    }

    # =========================================================================
    # Test: A pool with more than one CIDR
    # =========================================================================
    # When: Pools of every family set additionalCidrs
    # Then: Each entry is a VPCIpamPoolCidr of its own on that pool, with its
    #       external name and the policies of the pool's CIDR, next to that CIDR
    metav1alpha1.CompositionTest{
        metadata.name = "additional-cidrs-render-for-every-family"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-cidrs"
                spec = {
                    region = "us-east-1"
                    pools = {
                        ipv4 = [{
                            name = "v4"
                            cidr = "10.16.0.0/12"
                            cidrManagementPolicies = ["Observe"]
                            additionalCidrs = [
                                {name = "10-32-0-0-12", cidr = "10.32.0.0/12", externalName = "10.32.0.0/12_ipam-pool-0aaaaaaaaaaaaaaaa"}
                                {name = "second", cidr = "10.48.0.0/12"}
                            ]
                        }]
                        ipv6 = {
                            ula = [{name = "ula", netmaskLength = 48, additionalCidrs = [{name = "more", cidr = "fd12:3456:789b::/48"}]}]
                            gua = [{name = "gua", cidr = "2600:1f26:47:c000::/52", additionalCidrs = [{name = "more", cidr = "2600:1f26:47:d000::/52"}]}]
                        }
                    }
                }
            }
            observedResources = [_observed_ipam("test-cidrs")]
            assertResources = [
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-cidrs-v4-cidr"
                    spec.forProvider.cidr = "10.16.0.0/12"
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata = {
                        name = "test-cidrs-v4-cidr-10-32-0-0-12"
                        annotations = {"crossplane.io/external-name" = "10.32.0.0/12_ipam-pool-0aaaaaaaaaaaaaaaa"}
                    }
                    spec = {
                        managementPolicies = ["Observe"]
                        forProvider = {
                            cidr = "10.32.0.0/12"
                            ipamPoolIdRef.name = "test-cidrs-v4"
                            region = "us-east-1"
                            "(length(keys(@)))" = 3
                        }
                    }
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata = {
                        name = "test-cidrs-v4-cidr-second"
                        "(contains(keys(annotations), 'crossplane.io/external-name'))" = False
                    }
                    spec.forProvider.cidr = "10.48.0.0/12"
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-cidrs-ula-cidr-more"
                    spec = {
                        managementPolicies = ["*"]
                        forProvider = {cidr = "fd12:3456:789b::/48", ipamPoolIdRef.name = "test-cidrs-ula"}
                    }
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPoolCidr"
                    metadata.name = "test-cidrs-gua-cidr-more"
                    spec.forProvider = {cidr = "2600:1f26:47:d000::/52", ipamPoolIdRef.name = "test-cidrs-gua"}
                }
            ]
        }
    }

    # =========================================================================
    # Test: Deletion order around additional CIDRs
    # =========================================================================
    # When: A pool, its child pool and its additional CIDR are ready
    # Then: The child pool goes before the CIDR, and the CIDR before the pool
    metav1alpha1.CompositionTest{
        metadata.name = "additional-cidrs-are-protected"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-usages"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [
                        {name = "parent", cidr = "10.0.0.0/8", additionalCidrs = [{name = "more", cidr = "100.64.0.0/10"}]}
                        {name = "child", sourcePoolRef = "parent", cidr = "100.64.0.0/16"}
                    ]
                }
            }
            observedResources = [
                _observed_ipam("test-usages")
                _observed("VPCIpamPool", "test-usages-parent", "ipam-pool-parent", {id = "ipam-pool-parent", ipamScopeId = "ipam-scope-private-test"})
                _observed("VPCIpamPool", "test-usages-child", "ipam-pool-child", {id = "ipam-pool-child", ipamScopeId = "ipam-scope-private-test"})
                _observed("VPCIpamPoolCidr", "test-usages-parent-cidr-more", "ipam-pool-parent-cidr-more", {cidr = "100.64.0.0/10"})
            ]
            assertResources = [
                {
                    apiVersion = "protection.crossplane.io/v1beta1"
                    kind = "Usage"
                    metadata.name = "delete-test-usages-child-before-test-usages-parent-cidr-more"
                    spec = {
                        by = {kind = "VPCIpamPool", resourceRef.name = "test-usages-child"}
                        of = {kind = "VPCIpamPoolCidr", resourceRef.name = "test-usages-parent-cidr-more"}
                    }
                }
                {
                    apiVersion = "protection.crossplane.io/v1beta1"
                    kind = "Usage"
                    metadata.name = "delete-test-usages-parent-cidr-more-before-test-usages-parent"
                    spec = {
                        by = {kind = "VPCIpamPoolCidr", resourceRef.name = "test-usages-parent-cidr-more"}
                        of = {kind = "VPCIpamPool", resourceRef.name = "test-usages-parent"}
                    }
                }
            ]
        }
    }

    # =========================================================================
    # Test: Additional CIDRs wait with their pool
    # =========================================================================
    # When: A child pool's parent is not observed yet
    # Then: Neither the child pool nor any CIDR of it renders. resourceRefs lists
    #       every composed resource and lists are compared exactly.
    metav1alpha1.CompositionTest{
        metadata.name = "additional-cidrs-wait-for-their-pool"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-cidr-wait"
                spec = {
                    region = "us-east-1"
                    pools.ipv4 = [
                        {name = "parent", cidr = "10.0.0.0/8"}
                        {name = "child", sourcePoolRef = "parent", cidr = "10.16.0.0/12", additionalCidrs = [{name = "more", cidr = "10.32.0.0/12"}]}
                    ]
                }
            }
            observedResources = [_observed_ipam("test-cidr-wait")]
            assertResources = [
                {
                    apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                    kind = "IPAM"
                    metadata.name = "test-cidr-wait"
                    spec.crossplane.resourceRefs = [
                        _ref("VPCIpamPoolCidr", "test-cidr-wait-parent-cidr")
                        _ref("VPCIpamPool", "test-cidr-wait-parent")
                        _ref("VPCIpam", "test-cidr-wait")
                    ]
                }
            ]
        }
    }

    # =========================================================================
    # Test: A top-level GUA pool without a CIDR
    # =========================================================================
    # When: provisionCidr is false on one pool, true or unset on others, and
    #       false next to a stated cidr
    # Then: Only the first has no VPCIpamPoolCidr; an empty awsService in
    #       forProvider takes the place of the default
    metav1alpha1.CompositionTest{
        metadata.name = "ipv6-gua-pool-without-cidr"
        spec = {
            compositionPath = "apis/ipams/composition.yaml"
            xrdPath = "apis/ipams/definition.yaml"
            timeoutSeconds = 120
            validate = True
            xr = {
                apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                kind = "IPAM"
                metadata.name = "test-gua-bare"
                spec = {
                    region = "us-east-1"
                    pools.ipv6.gua = [
                        {name = "bare", provisionCidr = False, publicIpSource = "byoip", forProvider = {awsService = ""}}
                        {name = "stated", provisionCidr = False, cidr = "2600:1f26:47:c000::/52"}
                        {name = "asked", provisionCidr = True}
                        {name = "unset"}
                    ]
                }
            }
            observedResources = [_observed_ipam("test-gua-bare")]
            assertResources = [
                {
                    apiVersion = "aws.hops.ops.com.ai/v1alpha1"
                    kind = "IPAM"
                    metadata.name = "test-gua-bare"
                    spec.crossplane.resourceRefs = [
                        _ref("VPCIpamPoolCidr", "test-gua-bare-asked-cidr")
                        _ref("VPCIpamPoolCidr", "test-gua-bare-stated-cidr")
                        _ref("VPCIpamPoolCidr", "test-gua-bare-unset-cidr")
                        _ref("VPCIpamPool", "test-gua-bare-asked")
                        _ref("VPCIpamPool", "test-gua-bare-bare")
                        _ref("VPCIpamPool", "test-gua-bare-stated")
                        _ref("VPCIpamPool", "test-gua-bare-unset")
                        _ref("VPCIpam", "test-gua-bare")
                    ]
                }
                {
                    apiVersion = "ec2.aws.m.upbound.io/v1beta1"
                    kind = "VPCIpamPool"
                    metadata.name = "test-gua-bare-bare"
                    spec.forProvider = {publicIpSource = "byoip", awsService = ""}
                }
            ]
        }
    }

]

items = _items
