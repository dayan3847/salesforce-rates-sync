public class ExchangeRateCallouts {
  private static final String CAD = 'CAD';

  public class DateValue {
    public Date d;
    public Decimal v;

    /**
     * @param d Date of the exchange rate
     * @param v Value of the exchange rate
     */
    public DateValue(Date d, Decimal v) {
      this.d = d;
      this.v = v;
    }
  }

  public static Exchange_Rate__c[] getExchangeRates() {
    Http http = new Http();
    HttpRequest request = new HttpRequest();
    request.setEndpoint(
      'callout:Bank_of_Canada_API_Named/valet/observations/group/FX_RATES_DAILY/json?recent=1'
    );
    request.setMethod('GET');
    HttpResponse response = http.send(request);
    if (response.getStatusCode() != 200) {
      System.debug(
        'Callout failed with status code: ' + response.getStatusCode()
      );
      return null;
    }
    Exchange_Rate__c[] result = new List<Exchange_Rate__c>{};

    Schema.PicklistEntry[] currenciesPicklistEntryList = Exchange_Rate__c.From_Currency__c.getDescribe()
      .getPicklistValues();

    Map<String, Object> jsonResult = (Map<String, Object>) JSON.deserializeUntyped(
      response.getBody()
    );
    List<Object> observations = (List<Object>) jsonResult.get('observations');

    Map<String, DateValue> ratesToCAD = new Map<String, DateValue>();

    for (Object observationObj : observations) {
      Map<String, Object> observation = (Map<String, Object>) observationObj;
      // Date
      String dateString = (String) observation.get('d');
      Date d = Date.valueOf(dateString);

      for (Schema.PicklistEntry currencyPE : currenciesPicklistEntryList) {
        String currencyCode = currencyPE.getValue();
        if (currencyCode.equals(CAD)) {
          continue;
        }
        String key = 'FX' + currencyCode + CAD;
        if (!observation.containsKey(key)) {
          continue;
        }
        Map<String, Object> rateInfo = (Map<String, Object>) observation.get(
          key
        );
        String rateStr = (String) rateInfo.get('v');
        Decimal rate = Decimal.valueOf(rateStr);
        if (rate == null) {
          continue;
        }

        ratesToCAD.put(currencyCode, new DateValue(d, rate));

        Exchange_Rate__c exchangeRateToCAD = new Exchange_Rate__c();
        exchangeRateToCAD.Name = currencyCode + '-' + CAD + '-' + d.format();
        exchangeRateToCAD.From_Currency__c = currencyCode;
        exchangeRateToCAD.To_Currency__c = CAD;
        exchangeRateToCAD.Rate__c = rate;
        exchangeRateToCAD.Rate_Date__c = d;
        result.add(exchangeRateToCAD);

        // Also add the inverse rate
        if (rate > 0) {
          Exchange_Rate__c exchangeRateFromCAD = new Exchange_Rate__c();
          exchangeRateFromCAD.Name =
            CAD +
            '-' +
            currencyCode +
            '-' +
            d.format();
          exchangeRateFromCAD.From_Currency__c = CAD;
          exchangeRateFromCAD.To_Currency__c = currencyCode;
          exchangeRateFromCAD.Rate__c = 1 / rate;
          exchangeRateFromCAD.Rate_Date__c = d;
          result.add(exchangeRateFromCAD);
        }
      }
    }

    // Add cross rates between non-CAD currencies
    for (String originCurrency : ratesToCAD.keySet()) {
      DateValue rateFromOriginToCAD = ratesToCAD.get(originCurrency);
      for (String destinationCurrency : ratesToCAD.keySet()) {
        if (originCurrency == destinationCurrency) {
          continue;
        }
        DateValue rateDestinationToCAD = ratesToCAD.get(destinationCurrency);
        if (rateDestinationToCAD.v == 0) {
          continue; // Avoid division by zero
        }

        Date maxDate = rateFromOriginToCAD.d > rateDestinationToCAD.d
          ? rateFromOriginToCAD.d
          : rateDestinationToCAD.d;

        Decimal crossRateValue = rateFromOriginToCAD.v / rateDestinationToCAD.v;

        Exchange_Rate__c crossRate = new Exchange_Rate__c();
        crossRate.Name =
          originCurrency +
          '-' +
          destinationCurrency +
          '-' +
          maxDate.format();
        crossRate.From_Currency__c = originCurrency;
        crossRate.To_Currency__c = destinationCurrency;
        crossRate.Rate__c = crossRateValue;
        crossRate.Rate_Date__c = maxDate;
        result.add(crossRate);
      }
    }

    return result;
  }
}
