class AddReplacedFlowIdToActivityFlows < ActiveRecord::Migration[8.1]
  def change
    add_column :activity_flows, :replaced_flow_id, :bigint
    add_index :activity_flows, :replaced_flow_id, unique: true, where: "replaced_flow_id IS NOT NULL"
  end
end
