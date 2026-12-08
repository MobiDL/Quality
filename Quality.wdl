version 1.0

# MobiDL 2.0 - MobiDL 2 is a collection of tools wrapped in WDL to be used in any WDL pipelines.
# Copyright (C) 2026 MoBiDiC
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program. If not, see <https://www.gnu.org/licenses/>.
import "modules/GATK4.wdl" as runGatk
import "modules/bcftools.wdl" as runBcftools
import "modules/bedtools.wdl" as runBedtools
import "modules/sambamba.wdl" as runSambamba
import "modules/samtools.wdl" as runSamtools
import "modules/utilities.wdl" as runUtilities

workflow Quality {
    meta {
        author: "Felix VANDERMEEREN"
        email: "felix.vandermeeren(at)chu-montpellier.fr"
        version: "0.0.1"
        date: "2026-11-26"
    }

    input {
        ## resources
        Int cpuHigh = 24
        Int cpuLow = 1
        Int memoryLow = 2500
        Int memoryHigh = 12000
        # memoryLow = scattered tasks =~ mem_per_cpu in HPC or not
        # memoryHigh = one cpu tasks => high mem ex 10Gb

        ## Global
        String sample
        File bam
        File bamIndex
        String outputPath
        File refFasta
        File refFai = refFasta + ".fai"
        File refDict
        File targetBed
        File baitBed = targetBed  # Default to 'targetBed'

        ## computePoorCoverage
        Int bedtoolsLowCoverage = 20
        Int bedToolsSmallInterval = 20
        String genomeVersion = "hg38"

        ## computeCoverage
        Int minCovBamQual = 30

        ## Identito (default = SNPXplex. rsIDs order here will be maintained)
        String idList = "rs11702450,rs843345,rs1058018,rs8017,rs3738494,rs1065483,rs2839181,rs11059924,rs2075144,rs6795772,rs456261,rs1131620,rs2231926,rs352169,rs3739160"
        File? identitoBed  # To perform pileup+call on identito pos

        ## covreport
        Boolean runCovReport = true
        String covReportDir = "/bioinfo/softs/CovReport2"
        File geneFile = "ns.txt"
    }

    call runSambamba.flagstat { input:
        threads = cpuHigh,
        memory = memoryLow,
        name = sample,
        outputPath = outputPath,
        subdir = "coverage",
        bamIndex = bamIndex,
        bam = bam,
    }

    call runGatk.collectMultipleMetrics { input:
        threads = cpuLow,
        memory = memoryHigh,
        name = sample,
        outputPath = outputPath,
        subdir = "PicardQualityDir",
        refFasta = refFasta,
        refFai = refFai,
        bamIndex = bamIndex,
        bam = bam,
    }

    # collectHsMetrics only support 'GATK intervals' as input (not BED)
    call runGatk.bedToPicardIntervalList as bedToPicardIntervalListTarget { input:
        threads = cpuLow,
        memory = memoryLow,
        outputPath = outputPath,
        subdir = "intervals",
        refDict = refDict,
        bed = targetBed,
    }
    call runGatk.bedToPicardIntervalList as bedToPicardIntervalListBait { input:
        threads = cpuLow,
        memory = memoryLow,
        outputPath = outputPath,
        subdir = "intervals",
        bait = true,
        refDict = refDict,
        bed = baitBed,
    }

    call runGatk.collectHsMetrics { input:
        threads = cpuLow,
        memory = memoryHigh,
        name = sample,
        outputPath = outputPath,
        subdir = "PicardQualityDir",
        refFasta = refFasta,
        refFai = refFai,
        bamIndex = bamIndex,
        bam = bam,
        baitIntervals = bedToPicardIntervalListBait.picardIntervals,
        targetIntervals = bedToPicardIntervalListTarget.picardIntervals,
    }

    call runBedtools.computeGenomecov { input:
        threads = cpuLow,
        memory = memoryHigh,
        name = sample,
        outputPath = outputPath,
        subdir = "coverage",
        intervalBedFile = targetBed,
        bedtoolsLowCoverage = bedtoolsLowCoverage,
        bamIndex = bamIndex,
        bam = bam,
    }

    call runBedtools.computePoorCoverage { input:
        threads = cpuLow,
        memory = memoryHigh,
        name = sample,
        outputPath = outputPath,
        subdir = "coverage",
        genomeVersion = genomeVersion,
        bedToolsSmallInterval = bedToolsSmallInterval,
        genomecovFile = computeGenomecov.outputFile,
    }

    call runSamtools.bedcov { input:
        threads = cpuLow,
        memory = memoryHigh,
        name = sample,
        outputPath = outputPath,
        subdir = "coverage",
        intervalBedFile = targetBed,
        bam = bam,
        bamIndex = bamIndex,
        minCovBamQual = minCovBamQual,
    }

    call runBedtools.computeCoverage { input:
        threads = cpuLow,
        memory = memoryHigh,
        name = sample,
        outputPath = outputPath,
        subdir = "coverage",
        bedCovFile = bedcov.outputBedcov,
    }

    call runBedtools.computeCoverageClamms { input:
        threads = cpuLow,
        memory = memoryHigh,
        name = sample,
        outputPath = outputPath,
        subdir = "coverage",
        bedCovFile = bedcov.outputBedcov,
    }

    if (runCovReport) {
        call runUtilities.covReport { input:
            threads = cpuLow,
            memory = memoryLow,
            name = sample,
            outputPath = outputPath,
            covReportDir = covReportDir,
            bam = bam,
            bamIndex = bamIndex,
            genomeVersion = genomeVersion,
            geneFile = geneFile,
        }
    }

    if (defined(identitoBed)) {
        call runBcftools.mpileupCall as mpileupCallIdentito { input:
            threads = cpuLow,
            memory = memoryLow,
            name = sample,
            suffix = "_identito",
            outputPath = outputPath,
            refFai = refFai,
            refFasta = refFasta,
            regionsFile = identitoBed,
            bam = bam,
            bamIndex = bamIndex,
        }

        call runBcftools.GTfromSnpsBed as GTfromSnpsBedIdentito { input:
            threads = cpuLow,
            memory = memoryLow,
            name = sample,
            outputPath = outputPath,
            subdir = "PicardQualityDir",
            snpsBed = identitoBed,
            vcf = mpileupCallIdentito.outputVcf,
        }
    }

    output {
        File sambambaFlagstat = flagstat.outputFile
        File gatkCollectMultipleMetricsalignmentSummaryMetricsTxt = collectMultipleMetrics.alignmentSummaryMetricsTxt
        File gatkCollectMultipleMetricsBaseDistributionByCycleMetricsTxt = collectMultipleMetrics.baseDistributionByCycleMetricsTxt
        File gatkCollectMultipleMetricsBaseDistributionByCycleMetricsPdf = collectMultipleMetrics.baseDistributionByCycleMetricsPdf
        File gatkCollectMultipleMetricsInsertSizeMetricsTxt = collectMultipleMetrics.insertSizeMetricsTxt
        File gatkCollectMultipleMetricsInsertSizeMetricsPdf = collectMultipleMetrics.insertSizeMetricsPdf
        File gatkCollectMultipleMetricsQualityByCycleMetricsTxt = collectMultipleMetrics.qualityByCycleMetricsTxt
        File gatkCollectMultipleMetricsQualityByCycleMetricsPdf = collectMultipleMetrics.qualityByCycleMetricsPdf
        File gatkCollectMultipleMetricsQualityDistributionMetricsTxt = collectMultipleMetrics.qualityDistributionMetricsTxt
        File gatkCollectMultipleMetricsQualityDistributionMetricsPdf = collectMultipleMetrics.qualityDistributionMetricsPdf
        File gatkCollectHsMetrics = collectHsMetrics.outputFile
        File bedtoolsComputeGenomecov = computeGenomecov.outputFile
        File bedtoolsPoorCoverage = computePoorCoverage.outputFile
        File samtoolsBedcov = bedcov.outputBedcov
        File bedtoolsComputeCoverage = computeCoverage.outputFile
        File bedtoolsComputeCoverageClamms = computeCoverageClamms.outputFile
        File? utilitiesCovReport = covReport.outputFile
        File? bcftoolsMpileupCallIdentito = mpileupCallIdentito.outputVcf
        File? bcftoolsGTfromSnpsBedIdentito = GTfromSnpsBedIdentito.outputFile
    }
}
