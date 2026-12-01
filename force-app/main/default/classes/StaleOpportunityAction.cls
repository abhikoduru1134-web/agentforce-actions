/**
 * Agentforce invocable action: find stale open Opportunities.
 * Read-only by design — finding is safe to automate; acting (clone/close)
 * requires separate human confirmation.
 * WITH USER_MODE enforces sharing/FLS. Inputs validated and capped.
 */
public with sharing class StaleOpportunityAction {

    public class Request {
        @InvocableVariable(label='Min Days Inactive' description='Minimum days since last modification. Default 90.')
        public Integer minDaysInactive;
        @InvocableVariable(label='Max Results' description='Maximum results to return (1-50). Default 10.')
        public Integer maxResults;
    }

    public class Result {
        @InvocableVariable(label='Opportunity Id') public Id opportunityId;
        @InvocableVariable(label='Opportunity Name') public String opportunityName;
        @InvocableVariable(label='Account Name') public String accountName;
        @InvocableVariable(label='Amount') public Decimal amount;
        @InvocableVariable(label='Days Inactive') public Integer daysInactive;
    }

    @InvocableMethod(
        label='Find Stale Opportunities'
        description='Returns open Opportunities not modified within the given window, largest first. Read-only.'
        category='Agentforce'
    )
    public static List<List<Result>> findStale(List<Request> requests) {
        List<List<Result>> allResults = new List<List<Result>>();
        for (Request req : requests) {
            allResults.add(findStale(req));
        }
        return allResults;
    }

    private static List<Result> findStale(Request req) {
        Integer days = (req.minDaysInactive == null) ? 90 : req.minDaysInactive;
        Integer cap = (req.maxResults == null) ? 10 : req.maxResults;
        if (days < 7 || days > 730) {
            throw new IllegalArgumentException('minDaysInactive must be between 7 and 730.');
        }
        if (cap < 1 || cap > 50) {
            throw new IllegalArgumentException('maxResults must be between 1 and 50.');
        }
        Datetime cutoff = Datetime.now().addDays(-days);
        List<Result> out = new List<Result>();
        for (Opportunity opp : [
            SELECT Id, Name, Account.Name, Amount, LastModifiedDate
            FROM Opportunity
            WHERE IsClosed = false AND LastModifiedDate < :cutoff
            WITH USER_MODE
            ORDER BY Amount DESC NULLS LAST
            LIMIT :cap
        ]) {
            Result r = new Result();
            r.opportunityId = opp.Id;
            r.opportunityName = opp.Name;
            r.accountName = opp.Account == null ? null : opp.Account.Name;
            r.amount = opp.Amount;
            r.daysInactive = opp.LastModifiedDate.date().daysBetween(Date.today());
            out.add(r);
        }
        return out;
    }
}
