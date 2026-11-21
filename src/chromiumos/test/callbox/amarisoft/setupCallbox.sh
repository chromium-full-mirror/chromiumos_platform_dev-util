#!/bin/bash
#
# Copyright 2023 The ChromiumOS Authors
# Use of this source code is governed by a BSD-style license that can be
# found in the LICENSE file.
#
# Sets up the amarisoft callbox with the 4G eNode-B configuration.

dir=$(pwd -P)

# Generate cros-sib2_3.asn from Amarisoft's shipped sib2_3.asn with
# powerRampingStep raised to dB4 before touching configs or stopping lte.
src_sib="/root/enb/config/sib2_3.asn"
dst_sib="/root/enb/config/cros-sib2_3.asn"
# Match an uncommented powerRampingStep line with a valid enum (dB0/2/4/6).
ramp_re='^([[:space:]]*powerRampingStep[[:space:]]+)dB(0|2|4|6)([[:space:]]*,.*|[[:space:]]*)$'
if [ ! -f "${src_sib}" ] || [ ! -r "${src_sib}" ]; then
  echo "Missing or unreadable stock SIB2/3 file: ${src_sib}" >&2
  exit 1
fi
# Verify exactly one matching line exists before writing cros-sib2_3.asn.
if [ "$(grep -cE "${ramp_re}" "${src_sib}")" -ne 1 ]; then
  echo "Expected exactly one powerRampingStep entry in ${src_sib}" >&2
  exit 1
fi
# Preserve leading indentation (\1) and trailing comma/comment (\3).
sed -E "s/${ramp_re}/"'\1dB4\3/' "${src_sib}" > "${dst_sib}" || exit 1


cp -r enb/* /root/enb/ || exit
cp -r mme/* /root/mme/ || exit

cd /root/enb/config/ || exit
# setup 4G radio
#ln -sfn cros.enb.cfg enb.cfg
# setup 5G radio with handover
ln -sfn cros-gnb-nsa-ho-lte.cfg enb.cfg

cd /root/mme/config/ || exit
ln -sfn cros-mme-ims.cfg mme.cfg
ln -sfn cros-ims.cfg ims.cfg

service lte stop
# find out how many SDR cards are there in the callbox, and set the value in the configuration files
cros_sdr_count="$(/root/enb/config/sdr/sdr_util version | grep "/dev/sdr" | uniq | wc -l)"
if [ "${cros_sdr_count}" -eq 0 ]; then
  echo "Cannot find any SDR cards" >&2
  exit 1
fi
echo "#define CROS_SDR_COUNT ${cros_sdr_count}" > /root/enb/config/cros_sdr_count.cfg

# Configure log rotation for lte services.
printf 'source ots.default.cfg\nLOG_SIZE="5M"\nLOG_COUNT="10K"\n' > /root/ots/config/cros-ots.cfg
ln -sfn cros-ots.cfg /root/ots/config/ots.cfg

service lte start

cd "${dir}"
source setupCrosServer.sh
source setupFileServer.sh
source setupNAT64.sh
source setupDNS.sh
