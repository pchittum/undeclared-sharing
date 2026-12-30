/**
 * Sets up the Work Report demo: the restricted user, its permission sets and the demo records.
 * Called by the workReportDemoSetup LWC and by the anonymous Apex scripts in scripts/apex.
 * Every query and DML statement runs in user mode, and only an admin with Manage Users may run it.
 */
public with sharing class WorkReportDemoSetup {
  @TestVisible
  private static String restrictedUserFederationId = 'undeclared-sharing-restricted-user';
  @TestVisible
  private static final Set<String> HAND_OVER_NAMES = new Set<String>{
    'WR-001',
    'WR-002',
    'WR-003'
  };
  @TestVisible
  private static Integer forcedRandomIndex;

  private static final String RESOURCE_NAME = 'WorkReportDemoData';
  private static final String ADMIN_PERMSET = 'Work_Report_Admin';
  private static final String USER_PERMSET = 'Work_Report_User';
  private static final String PROFILE_NAME = 'Standard Platform User';

  /** Raised when the demo setup can't proceed. */
  public class DemoSetupException extends Exception {
  }

  /**
   * Gives the running user Work_Report_Admin, creates the restricted user if missing and
   * gives it Work_Report_User. Safe to run repeatedly.
   */
  @AuraEnabled
  public static void setUpUsers() {
    try {
      requireManageUsers();
      Id runningUserId = UserInfo.getUserId();
      ensureAssignment(runningUserId, ADMIN_PERMSET);
      ensureAssignment(findOrCreateRestrictedUser(runningUserId), USER_PERMSET);
    } catch (Exception e) {
      throw auraError(e);
    }
  }

  /**
   * Replaces all Work Reports with the demo records and hands three of them to the restricted user.
   * @return the number of records inserted
   */
  @AuraEnabled
  public static Integer loadDemoRecords() {
    try {
      requireManageUsers();
      deleteAllWorkReports();
      List<Work_Report__c> reports = buildReports();
      insert as user reports;
      handOverWorkReports();
      return reports.size();
    } catch (Exception e) {
      throw auraError(e);
    }
  }

  /** Deletes every Work Report the running user can see. */
  public static void deleteAllWorkReports() {
    requireManageUsers();
    List<Work_Report__c> reports = [
      SELECT Id
      FROM Work_Report__c
      WITH USER_MODE
    ];
    delete as user reports;
  }

  /** Makes the restricted user the owner of WR-001 to WR-003. */
  public static void handOverWorkReports() {
    requireManageUsers();
    List<User> restricted = [
      SELECT Id
      FROM User
      WHERE
        FederationIdentifier = :restrictedUserFederationId
        AND IsActive = TRUE
      WITH USER_MODE
    ];
    if (restricted.size() != 1) {
      throw new DemoSetupException(
        'Expected exactly one active restricted user but found ' +
          restricted.size() +
          '.'
      );
    }
    List<Work_Report__c> reports = [
      SELECT Id
      FROM Work_Report__c
      WHERE Name IN :HAND_OVER_NAMES
      WITH USER_MODE
    ];
    if (reports.size() != HAND_OVER_NAMES.size()) {
      throw new DemoSetupException(
        'Expected ' +
          HAND_OVER_NAMES.size() +
          ' demo Work Reports to hand over but found ' +
          reports.size() +
          '.'
      );
    }
    for (Work_Report__c report : reports) {
      report.OwnerId = restricted[0].Id;
    }
    update as user reports;
  }

  private static void requireManageUsers() {
    Boolean allowed = false;
    try {
      allowed = ![
          SELECT Id
          FROM PermissionSetAssignment
          WHERE
            AssigneeId = :UserInfo.getUserId()
            AND PermissionSet.PermissionsManageUsers = TRUE
          WITH USER_MODE
          LIMIT 1
        ]
        .isEmpty();
    } catch (QueryException e) {
      allowed = false;
    }
    if (!allowed) {
      throw new DemoSetupException(
        'Only an admin with Manage Users can run the Work Report demo setup.'
      );
    }
  }

  private static AuraHandledException auraError(Exception e) {
    AuraHandledException aura = new AuraHandledException(e.getMessage());
    aura.setMessage(e.getMessage());
    return aura;
  }

  private static void ensureAssignment(Id userId, String permissionSetName) {
    List<PermissionSetAssignment> existing = [
      SELECT Id
      FROM PermissionSetAssignment
      WHERE AssigneeId = :userId AND PermissionSet.Name = :permissionSetName
      WITH USER_MODE
      LIMIT 1
    ];
    if (existing.isEmpty()) {
      PermissionSet permSet = [
        SELECT Id
        FROM PermissionSet
        WHERE Name = :permissionSetName
        WITH USER_MODE
        LIMIT 1
      ];
      insert as user new PermissionSetAssignment(
        AssigneeId = userId,
        PermissionSetId = permSet.Id
      );
    }
  }

  private static Id findOrCreateRestrictedUser(Id runningUserId) {
    List<User> existing = [
      SELECT Id
      FROM User
      WHERE FederationIdentifier = :restrictedUserFederationId
      WITH USER_MODE
      LIMIT 1
    ];
    if (!existing.isEmpty()) {
      return existing[0].Id;
    }
    User running = [
      SELECT TimeZoneSidKey, LocaleSidKey, LanguageLocaleKey, EmailEncodingKey
      FROM User
      WHERE Id = :runningUserId
      WITH USER_MODE
    ];
    Profile profile = [
      SELECT Id
      FROM Profile
      WHERE Name = :PROFILE_NAME
      WITH USER_MODE
      LIMIT 1
    ];
    String login =
      restrictedUserFederationId +
      '@' +
      UserInfo.getOrganizationId().toLowerCase() +
      '.example.com';
    User restricted = new User(
      FirstName = 'Demo',
      LastName = 'Restricted',
      Alias = 'rdemo',
      Username = login,
      Email = login,
      FederationIdentifier = restrictedUserFederationId,
      ProfileId = profile.Id,
      TimeZoneSidKey = running.TimeZoneSidKey,
      LocaleSidKey = running.LocaleSidKey,
      LanguageLocaleKey = running.LanguageLocaleKey,
      EmailEncodingKey = running.EmailEncodingKey
    );
    insert as user restricted;
    return restricted.Id;
  }

  private static List<Work_Report__c> buildReports() {
    StaticResource resource = [
      SELECT Body
      FROM StaticResource
      WHERE Name = :RESOURCE_NAME
      WITH USER_MODE
      LIMIT 1
    ];
    List<Work_Report__c> reports = new List<Work_Report__c>();
    for (Map<String, String> row : parseCsv(resource.Body.toString())) {
      Work_Report__c report = toReport(row);
      report.Status__c = pickRandom(Work_Report__c.Status__c);
      report.Customer_Feedback__c = pickRandom(
        Work_Report__c.Customer_Feedback__c
      );
      reports.add(report);
    }
    return reports;
  }

  private static Work_Report__c toReport(Map<String, String> row) {
    Map<String, Schema.SObjectField> fields = Schema.SObjectType.Work_Report__c.fields.getMap();
    Work_Report__c report = new Work_Report__c();
    for (String column : row.keySet()) {
      Schema.SObjectField field = fields.get(column);
      report.put(field, convertValue(field, row.get(column)));
    }
    return report;
  }

  private static Object convertValue(Schema.SObjectField field, String value) {
    if (field.getDescribe().getType() == Schema.DisplayType.DATE) {
      return Date.valueOf(value);
    }
    return value;
  }

  @TestVisible
  private static List<Map<String, String>> parseCsv(String body) {
    List<Map<String, String>> rows = new List<Map<String, String>>();
    List<String> header;
    for (String rawLine : body.split('\n')) {
      String line = rawLine.removeEnd('\r');
      if (String.isBlank(line)) {
        continue;
      }
      if (header == null) {
        header = line.split(',');
        continue;
      }
      List<String> cells = line.split(',', -1);
      if (cells.size() != header.size()) {
        throw new DemoSetupException(
          'Row "' +
            line +
            '" has ' +
            cells.size() +
            ' columns but the header has ' +
            header.size() +
            '.'
        );
      }
      Map<String, String> row = new Map<String, String>();
      for (Integer i = 0; i < header.size(); i++) {
        row.put(header[i], cells[i]);
      }
      rows.add(row);
    }
    return rows;
  }

  @TestVisible
  private static String pickRandom(Schema.SObjectField field) {
    List<String> values = new List<String>();
    for (Schema.PicklistEntry entry : field.getDescribe().getPicklistValues()) {
      if (entry.isActive()) {
        values.add(entry.getValue());
      }
    }
    Integer seed = forcedRandomIndex ?? Crypto.getRandomInteger();
    Integer index = Math.abs(Math.mod(seed, values.size()));
    return values[index];
  }
}
