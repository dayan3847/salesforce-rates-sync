@isTest
private class ExchangeRateCalloutsTest {
  @isTest
  static void testGetExchangeRates() {
    StaticResourceCalloutMock mock = new StaticResourceCalloutMock();
    mock.setStatusCode(200);
    mock.setHeader('Content-Type', 'application/json');
    mock.setStaticResource('BankOfCanadaAPIResponse');
    Test.setMock(HttpCalloutMock.class, mock);

    Test.startTest();
    Exchange_Rate__c[] exchangeRates = ExchangeRateCallouts.getExchangeRates();
    Test.stopTest();

    System.assertNotEquals(
      null,
      exchangeRates,
      'Exchange rates list should not be null'
    );
    System.assert(
      exchangeRates.size() > 0,
      'Exchange rates should be returned'
    );
  }
}
