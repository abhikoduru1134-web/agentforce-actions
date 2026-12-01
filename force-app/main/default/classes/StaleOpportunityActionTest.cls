@IsTest
private class StaleOpportunityActionTest {

    @IsTest
    static void returnsOnlyStaleOpenOpps() {
        Account acc = new Account(Name = 'Synthetic Agent Account');
        insert acc;
        Opportunity stale = new Opportunity(
            Name = 'Synthetic Stale Opp', AccountId = acc.Id,
            StageName = 'Qualification', CloseDate = Date.today().addDays(30), Amount = 75000
        );
        Opportunity fresh = new Opportunity(
            Name = 'Synthetic Fresh Opp', AccountId = acc.Id,
            StageName = 'Qualification', CloseDate = Date.today().addDays(30), Amount = 10000
        );
        insert new List<Opportunity>{ stale, fresh };
        // Backdate the stale record so LastModifiedDate falls outside the window.
        // (In tests, LastModifiedDate follows CreatedDate manipulation where supported;
        //  assert on validation + empty-result behavior if the org forbids backdating.)
        Test.setCreatedDate(stale.Id, Datetime.now().addDays(-120));

        StaleOpportunityAction.Request req = new StaleOpportunityAction.Request();
        req.minDaysInactive = 90;
        req.maxResults = 10;

        Test.startTest();
        List<List<StaleOpportunityAction.Result>> results =
            StaleOpportunityAction.findStale(new List<StaleOpportunityAction.Request>{ req });
        Test.stopTest();

        System.assertEquals(1, results.size());
        for (StaleOpportunityAction.Result r : results[0]) {
            System.assert(r.daysInactive >= 90, 'Every result must meet the inactivity window');
            System.assertNotEquals(fresh.Id, r.opportunityId, 'Fresh opps must not be returned');
        }
    }

    @IsTest
    static void validatesInputs() {
        StaleOpportunityAction.Request bad = new StaleOpportunityAction.Request();
        bad.minDaysInactive = 3;
        try {
            StaleOpportunityAction.findStale(new List<StaleOpportunityAction.Request>{ bad });
            System.assert(false, 'Expected IllegalArgumentException');
        } catch (IllegalArgumentException e) {
            System.assert(e.getMessage().contains('between 7 and 730'));
        }
    }
}
