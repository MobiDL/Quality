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
import "modules/bcftools.wdl" as runBcftools

workflow QualityVCF {
    meta {
        author: "Felix VANDERMEEREN"
        email: "felix.vandermeeren(at)chu-montpellier.fr"
        version: "0.0.1"
        date: "2026-11-26"
    }

    input {
        ## Global
        String sample
        File vcf
        File? vcfIndex
        String vcSuffix
        String outputPath

        ## Identito
        String? idList  # To collect identito SNP from VCF
    }

    call runBcftools.stats { input:
        name = sample,
        outputPath = outputPath,
        subdir = "PicardQualityDir",
        suffix = vcSuffix,
        vcfIndex = vcfIndex,
        vcf = vcf,
    }

    if (defined(idList)) {
        call runBcftools.GTfromIDs as GTfromIDsIdentito { input:
            name = "Identito",
            outputPath = outputPath,
            subdir = "PicardQualityDir",
            idList = select_first([idList]),
            vcf = vcf,
        }
    }

    output {
        File bcftoolsStats = stats.outputFile
        File? bcftoolsGTfromIDsIdentito = GTfromIDsIdentito.outputFile
    }
}
