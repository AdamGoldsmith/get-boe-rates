#!/usr/bin/env bash

script_name="$(basename "${BASH_SOURCE[0]}")"
boe_url="https://www.bankofengland.co.uk/boeapps/database/fromshowcolumns.asp"
from_date="01/Jan/2000"
to_date="now"

USAGE="Usage: ${script_name} [-f <FROM DATE>] [-t <TO_DATE>] [-a] [-g] [-d <OUTPUT FILE>] [-h]"
HELP="Shows the historical data for the Bank of England's rate changes.

${USAGE}

  -f = Set FROM date in format DD/MMM/YYYY (defaults to \"${from_date}\")
  -t = Set TO date in format DD/MMM/YYYY (defaults to \"${to_date}\")
  -a = Show ALL dates - when not set, only shows dates the rate changed (still honours FROM & TO date range)
  -g = Show a graph of rate changes (disables '-a' show ALL dates)
  -d = Dump data to file in CSV format (overwrites any existing file contents)
  -h = Show help and usage
"

exit_script() {
  # Print message & exit
  # Usage: exit_script <"TEXT TO DISPLAY"> <EXIT CODE>
  # Exits with RC 0 if <EXIT CODE> is unspecified
  printf "%s\n" "${1}"
  exit "${2:-0}"
}

get_rates() {
  # Get BoE rates data
  # Usage: get_rates [<CSV>]
  # CSV: 0 = pretty output; 1 = CSV with header output

  [[ $1 -eq 1 ]] && printf "date,rate\n"

  curl -fsS \
    "https://www.bankofengland.co.uk/boeapps/database/_iadb-fromshowcolumns.asp?csv.x=yes&Datefrom=${from_date}&Dateto=${to_date}&SeriesCodes=IUDBEDR&CSVF=TN&UsingCodes=Y&VPD=Y&VFD=N" |
  awk -F, \
    -v all_dates="${all_dates:-0}" \
    -v csv_format="$1" '
      BEGIN {
        sep = csv_format ? "," : ": "
      }

      # Skip header
      NR == 1 { next }

      {
        date = $1
        value = $2

        # Remove quotes and CRs
        gsub(/"/, "", date)
        gsub(/"/, "", value)
        sub(/\r$/, "", value)

        if (all_dates || value != last_value) {
          print date sep value
          last_value = value
        }
      }
    '
}

graph_ascii() {
  awk '
    BEGIN {
      FS=": "
    }

    {
      dates[++n] = $1
      vals[n] = $2 + 0

      if (n == 1 || vals[n] < min) min = vals[n]
      if (n == 1 || vals[n] > max) max = vals[n]
    }

    END {
      height = 10
      width = NR

      step = (max - min) / height
      if (step == 0) step = 1

      print "ASCII Graph"
      print ""

      # Y-axis + plot
      for (i = height; i >= 0; i--) {
        threshold = min + step * i
        line = sprintf("%6.2f | ", threshold)

        for (j = 1; j <= width; j++) {
          val = vals[j]

          # plot point if close to this band
          if (val >= threshold && val < threshold + step) {
            line = line "* "
          } else {
            line = line "  "
          }
        }
        print line
      }

      # X-axis line
      line = "       +"
      for (i = 1; i <= width * 2; i++) line = line "-"
      print line

      first = dates[1]
      last  = dates[n]

      # build a blank canvas that matches graph width EXACTLY
      label = "        "
      for (i = 1; i <= width * 2; i++) label = label " "

      # place first label at start (fixed position)
      label = substr(label,1,8) first substr(label,9)

      # place last label at end (fixed position based on width*2 grid)
      pos = 18 + (width * 2) - length(last)
      if (pos < 1) pos = 1

      label = substr(label,1,pos) last

      print label
    }
  '
}

while getopts :f:t:agd:h name
do
  case "${name}" in
    f)  from_date="${OPTARG}" ;;
    t)  to_date="${OPTARG}" ;;
    a)  all_dates=1 ;;
    g)  show_graph=1 ;;
    d)  dump_file="${OPTARG}" ;;
    h)  printf "\n%s\n" "${HELP}" && exit_script ;;
    :)  printf "ERROR: -%s requires an argument\n" "${OPTARG}" && exit_script "${USAGE}" 1 ;;
    \?) printf "ERROR: Uknown option -%s\n" "${OPTARG}" && exit_script "${USAGE}" 1 ;;
  esac
done

[[ -n "${dump_file}" ]] && get_rates 1 > "${dump_file}" && exit_script "" 0

if [[ -n "${show_graph}" ]]; then
  all_dates=0
  get_rates 0 | graph_ascii
else
  get_rates 0
fi


