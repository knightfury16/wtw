#!/usr/bin/env zsh

## User Input
##  - what options to allow
## sample request
## Usage: ./weather.sh [OPTION]... [LOCATION]
# -d, --days NUMBER    Show forecast for NUMBER days (default: 1)
# -c, --celsius        Show temperature in Celsius (default)
# -f, --fahrenheit     Show temperature in Fahrenheit
# -h, --help           Show this help message

# Set the default values
DAYS=1
TEMPERATURE_UNIT='celsius'
LOCATION=''
TEMP_C=''
TEMP_F=''
HUMIDITY=''
CONDITION=''
CODE=''
READ_LOCATION=''
FORECAST=''



show_help() {
    cat <<EOF
Usage: ./weather.sh [OPTIONS]... [LOCATION]
Show specified weather for the specified location.

Options:
    -d, --days NUMBER    Show forecast for NUMBER days (default: 1)
    -c, --celsius        Show temperature in Celsius (default)
    -f, --fahrenheit     Show temperature in Fahrenheit
    -h, --help           Show this help message

Example:
    ./weather.sh -d 3 -f "New York"  # 3-day forecast for New York in Fahrenheit
    ./weather.sh London              # Today's forecast for London in Celsius
EOF
}

while [[ "$#" -gt 0 ]]; do
    case "$1" in
    -d | --days)
        if [[ "$2" =~ ^[0-9]+$ ]]; then
            DAYS=$2
            if [[ $DAYS -gt 7 ]]; then
                echo "Choose days number within 1 to 7" >&2
                exit 1
            fi
            shift 2
        else
            echo "Error: the argument for "$1" must be a number" >&2
            exit 1
        fi
        ;;
    --days=*)
        DAYS="${1#*=}"
        if ! [[ "$DAYS" =~ ^[0-9]+$ ]]; then
            echo "Error: the argument for --days must be a number" >&2
            exit 1
        fi
        shift
        ;;
    -c | --celsius)
        # this is default so just shift
        shift
        ;;
    -f | --fahrenheit)
        TEMPERATURE_UNIT='fahrenheit'
        shift
        ;;
    -h | --help)
        #show help
        show_help
        exit 0
        ;;
    -*)
        echo "Error: Unknown option: $1" >&2
        echo "Try './weather.sh --help' for more information." >&2
        exit 1
        ;;
    *)
        # Location here
        if [[ -z $LOCATION ]]; then
            LOCATION=$1
        else
            LOCATION="$LOCATION $1"
        fi
        shift
        ;;
    esac
done

get_location_from_ip()
{
    IP=$(curl -s "https://ifconfig.me")
    info=$(curl -s "https://ipinfo.io/$IP")
    location=$(echo $info | jq -r .city) # -r option is important here without it the output is within qoute like "London", and this mess up the request 

    if [[ -z $location ]];then
        echo "Fetching lcation from IP failed"
        exit 1
    fi

    LOCATION=$location
}

get_or_validate_location() {
    if [[ -z $LOCATION ]]; then
        get_location_from_ip
    fi
}

#Assure location here
get_or_validate_location


## HERE i have days, location and unit for sure

encode_location() {
    local string="$LOCATION"
    local encode_location=""
    local i

    for ((i = 0; i < ${#string}; i++)); do
        c=${string:$i:1} # takes single character
        case "$c" in
        [a-zA-Z0-9.~_-])
            encode_location+="$c"
            ;;
        ' ')
            encode_location+="%20"
            ;;
        *)
            echo "Failed on location encode"
            ;;
        esac
    done
    echo "$encode_location"
}

api_key_not_found_help() {
    cat <<EOF
.secret file not found.

Create a .secret file and paste only (no prefix) the api key in that file.
EOF
}

get_api_key() {

    # If file is not found and is not empty
    if ! [[ -s ./.secret ]]; then
        api_key_not_found_help
        exit 1
    fi
    cat ./.secret
}

fetch_weather() {
    request="https://api.weatherapi.com/v1/forecast.json?key=$(get_api_key)&q=$(encode_location)&days=$DAYS&aqi=no&alerts=no"
    local file_name="response1.json"
    curl -o ./$file_name $request >/dev/null 2>&1

    if ! [[ -f ./$file_name ]];then
        echo "Fetcing data failed"
        exit
    fi

    TEMP_C=$(cat ./$file_name | jq .current.temp_c)
    TEMP_F=$(cat ./$file_name | jq .current.temp_f)
    CONDITION=$(cat ./$file_name | jq -r .current.condition.text)
    CODE=$(cat ./$file_name | jq .current.condition.code)
    HUMIDITY=$(cat ./$file_name | jq .current.humidity)
    READ_LOCATION=$(cat ./$file_name | jq -r '.location.region + ", " + .location.name')
    FORECAST=$(cat ./$file_name | jq -r '.forecast.forecastday')

    # Clean the file
    rm ./$file_name
}
#Fetch weather here
fetch_weather

print_aschii_art()
{
    local file_name="aschii-art.json"

    if ! [[ -f ./$file_name ]];then
        echo "Aschii art file not found"
        exit 1
    fi

    cat ./$file_name | jq -r ".\"$CODE"\"
}

# Function to print weather forecast
print_weather_forcast()
{
    echo "--------------------------------------"
    echo
    echo "Forecast for the next $DAYS days"
    echo "--------------------------------------"
    echo

    echo "$FORECAST" | jq -c '.[]' | while  read -r item; do
    local date=$(echo $item | jq -r '.date')
    local avg_humidity=$(echo $item | jq -r '.day.avghumidity')

    local avg_temp=$(echo $item | jq -r '.day.avgtemp_c')

    if [[ $TEMPERATURE_UNIT != "celsius" ]];then
        avg_temp=$(echo $item | jq -r '.day.avgtemp_f')
    fi



    local condition=$(echo $item | jq -r '.day.condition.text')

    echo "Day: $date"

    if [[ $TEMPERATURE_UNIT == "celsius" ]];then
        echo "Avg. temperature will be $avg_temp C"
    else
        echo "Avg. temperature will be $avg_temp F"
    fi
    echo "Avg. humidity will be $avg_humidity%"

    echo "Condition for the day: $condition"
    echo "--------------------------------------"
    echo
    done
}

## Format the output. create achii character
print_weather()
{
    print_aschii_art

    if [[ $TEMPERATURE_UNIT == "celsius" ]];then
        echo "Current temperature of $READ_LOCATION is $TEMP_C C"
    else
        echo "Current temperature of $READ_LOCATION is $TEMP_F F"
    fi

    echo "Humidity is $HUMIDITY%"
    echo "Condition is $CONDITION"

    if [[ $DAYS > 1 ]];then
        print_weather_forcast
    fi
}
print_weather

